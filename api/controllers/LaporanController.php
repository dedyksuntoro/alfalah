<?php
declare(strict_types=1);

class LaporanController
{
    /**
     * Kumpulkan seluruh data rekapitulasi lintas modul untuk periode bulan tertentu (YYYY-MM).
     */
    private static function collectReportData(PDO $pdo, string $bulan): array
    {
        if (!preg_match('/^\d{4}-\d{2}$/', $bulan)) {
            $bulan = date('Y-m');
        }
        $tahun = substr($bulan, 0, 4);

        // 1. Saldo Kas Keseluruhan & Periode Bulan Terpilih
        $all = $pdo->query("
            SELECT
                COALESCE(SUM(CASE WHEN tipe = 'pemasukan' THEN nominal ELSE 0 END), 0) AS total_pemasukan,
                COALESCE(SUM(CASE WHEN tipe = 'pengeluaran' THEN nominal ELSE 0 END), 0) AS total_pengeluaran
            FROM keuangan_transaksi
        ")->fetch();

        // Saldo awal sebelum bulan terpilih
        $stmtAwal = $pdo->prepare("
            SELECT
                COALESCE(SUM(CASE WHEN tipe = 'pemasukan' THEN nominal ELSE -nominal END), 0) AS saldo_awal
            FROM keuangan_transaksi
            WHERE DATE_FORMAT(tanggal, '%Y-%m') < :bulan
        ");
        $stmtAwal->execute(['bulan' => $bulan]);
        $saldoAwal = (float) $stmtAwal->fetchColumn();

        // Ringkasan transaksi pada bulan terpilih
        $stmtPeriode = $pdo->prepare("
            SELECT
                COALESCE(SUM(CASE WHEN tipe = 'pemasukan' THEN nominal ELSE 0 END), 0) AS pemasukan_periode,
                COALESCE(SUM(CASE WHEN tipe = 'pengeluaran' THEN nominal ELSE 0 END), 0) AS pengeluaran_periode,
                COUNT(*) AS jumlah_transaksi
            FROM keuangan_transaksi
            WHERE DATE_FORMAT(tanggal, '%Y-%m') = :bulan
        ");
        $stmtPeriode->execute(['bulan' => $bulan]);
        $periode = $stmtPeriode->fetch();

        $masukPeriode      = (float) $periode['pemasukan_periode'];
        $keluarPeriode     = (float) $periode['pengeluaran_periode'];
        $surplusDefisit    = $masukPeriode - $keluarPeriode;
        $saldoAkhirPeriode = $saldoAwal + $surplusDefisit;

        // 1b. Rincian Saldo per Pos Kas
        $posRows = $pdo->query("
            SELECT p.id, p.nama_pos, p.kode_pos,
                COALESCE(SUM(CASE WHEN t.tipe = 'pemasukan' THEN t.nominal ELSE 0 END), 0) AS total_pemasukan,
                COALESCE(SUM(CASE WHEN t.tipe = 'pengeluaran' THEN t.nominal ELSE 0 END), 0) AS total_pengeluaran,
                (COALESCE(SUM(CASE WHEN t.tipe = 'pemasukan' THEN t.nominal ELSE 0 END), 0) -
                 COALESCE(SUM(CASE WHEN t.tipe = 'pengeluaran' THEN t.nominal ELSE 0 END), 0)) AS saldo_pos,
                COUNT(t.id) AS jumlah_transaksi
            FROM keuangan_pos p
            LEFT JOIN keuangan_transaksi t ON t.pos_id = p.id
            GROUP BY p.id
            ORDER BY p.id ASC
        ")->fetchAll();

        foreach ($posRows as &$pr) {
            $pr['total_pemasukan']   = (float) $pr['total_pemasukan'];
            $pr['total_pengeluaran'] = (float) $pr['total_pengeluaran'];
            $pr['saldo_pos']         = (float) $pr['saldo_pos'];
            $pr['jumlah_transaksi']  = (int) $pr['jumlah_transaksi'];
        }

        // 2. Rekap Per Kategori pada Bulan Terpilih
        $stmtKategori = $pdo->prepare("
            SELECT
                COALESCE(k.nama_kategori, 'Lain-lain') AS nama_kategori,
                t.tipe,
                COUNT(t.id) AS jumlah_item,
                SUM(t.nominal) AS total_nominal
            FROM keuangan_transaksi t
            LEFT JOIN keuangan_kategori k ON t.kategori_id = k.id
            WHERE DATE_FORMAT(t.tanggal, '%Y-%m') = :bulan
            GROUP BY t.tipe, k.nama_kategori
            ORDER BY t.tipe ASC, total_nominal DESC
        ");
        $stmtKategori->execute(['bulan' => $bulan]);
        $rekapKategori = $stmtKategori->fetchAll();

        // 2b. Daftar Mutasi Transaksi pada Bulan Terpilih (untuk tabel & Export Excel)
        $stmtTrans = $pdo->prepare("
            SELECT t.*,
                   COALESCE(k.nama_kategori, 'Lain-lain') AS nama_kategori,
                   COALESCE(p.nama_pos, 'Kas Utama') AS nama_pos,
                   p.kode_pos,
                   pr.nama_proyek,
                   d.judul AS judul_donasi,
                   a.nama_acara
            FROM keuangan_transaksi t
            LEFT JOIN keuangan_kategori k ON t.kategori_id = k.id
            LEFT JOIN keuangan_pos p ON t.pos_id = p.id
            LEFT JOIN proyek pr ON t.proyek_id = pr.id
            LEFT JOIN donasi d ON t.donasi_id = d.id
            LEFT JOIN acara a ON t.acara_id = a.id
            WHERE DATE_FORMAT(t.tanggal, '%Y-%m') = :bulan
            ORDER BY t.tanggal ASC, t.id ASC
        ");
        $stmtTrans->execute(['bulan' => $bulan]);
        $transaksiPeriode = $stmtTrans->fetchAll();

        // 3. Tren Bulanan pada Tahun Terpilih (lengkap 12 bulan agar grafik rapi)
        $stmtTren = $pdo->prepare("
            SELECT
                DATE_FORMAT(tanggal, '%Y-%m') AS periode_bulan,
                COALESCE(SUM(CASE WHEN tipe = 'pemasukan' THEN nominal ELSE 0 END), 0) AS pemasukan,
                COALESCE(SUM(CASE WHEN tipe = 'pengeluaran' THEN nominal ELSE 0 END), 0) AS pengeluaran
            FROM keuangan_transaksi
            WHERE YEAR(tanggal) = :tahun
            GROUP BY DATE_FORMAT(tanggal, '%Y-%m')
            ORDER BY periode_bulan ASC
        ");
        $stmtTren->execute(['tahun' => $tahun]);
        $rawTren = $stmtTren->fetchAll();
        $trenMap = [];
        foreach ($rawTren as $rt) {
            $trenMap[$rt['periode_bulan']] = [
                'periode_bulan' => $rt['periode_bulan'],
                'pemasukan'     => (float) $rt['pemasukan'],
                'pengeluaran'   => (float) $rt['pengeluaran'],
            ];
        }

        $namaBulanPendek = [1 => 'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
        $trenBulanan = [];
        for ($m = 1; $m <= 12; $m++) {
            $ym = sprintf('%s-%02d', $tahun, $m);
            $trenBulanan[] = [
                'periode_bulan' => $ym,
                'label_bulan'   => $namaBulanPendek[$m],
                'pemasukan'     => $trenMap[$ym]['pemasukan'] ?? 0.0,
                'pengeluaran'   => $trenMap[$ym]['pengeluaran'] ?? 0.0,
            ];
        }

        // 4. Rekap Progres Proyek Pembangunan
        $proyekRekap = $pdo->query("
            SELECT p.*,
                   kp.nama_pos, kp.kode_pos,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE proyek_id = p.id AND tipe = 'pemasukan'), 0) AS donasi_masuk_transaksi,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE proyek_id = p.id AND tipe = 'pengeluaran'), 0) AS realisasi_biaya_proyek,
                   COALESCE((SELECT COUNT(*) FROM keuangan_transaksi WHERE proyek_id = p.id AND tipe = 'pemasukan'), 0) AS jumlah_wakif
            FROM proyek p
            LEFT JOIN keuangan_pos kp ON p.pos_id = kp.id
            ORDER BY p.id DESC
        ")->fetchAll();

        foreach ($proyekRekap as &$p) {
            $target    = (float) ($p['target_dana'] ?? 0);
            $terkumpul = max((float) ($p['dana_terkumpul'] ?? 0), (float) ($p['donasi_masuk_transaksi'] ?? 0));
            $realisasi = (float) ($p['realisasi_biaya_proyek'] ?? 0);
            $pct       = ProyekController::hitungProgresPengerjaan($p);

            $p['target_dana']            = $target;
            $p['dana_terkumpul']         = $terkumpul;
            $p['realisasi_biaya_proyek'] = $realisasi;
            $p['sisa_dana_proyek']       = max(0.0, $terkumpul - $realisasi);
            $p['persentase_dana']        = $target > 0 ? round(min(100, ($terkumpul / $target) * 100), 1) : 0.0;
            $p['persentase_pengerjaan']  = $pct;
            $p['persentase_fisik']       = $pct;
            $p['jumlah_wakif']           = (int) ($p['jumlah_wakif'] ?? 0);
            if (($p['status'] ?? '') === 'berjalan') {
                $p['status'] = 'pengerjaan';
            }
        }

        // 5. Rekap Galang Dana & Donasi Sosial
        $donasiRekap = [];
        $donasiSummary = [
            'total_program'         => 0,
            'program_aktif'         => 0,
            'total_target'          => 0.0,
            'total_terkumpul'       => 0.0,
            'total_tersalurkan'     => 0.0,
            'total_sisa_siap_salur' => 0.0,
        ];
        try {
            $donasiRekap = $pdo->query("
                SELECT d.*,
                       kp.nama_pos, kp.kode_pos,
                       COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE donasi_id = d.id AND tipe = 'pemasukan'), 0) AS donasi_masuk_aktual,
                       COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE donasi_id = d.id AND tipe = 'pengeluaran'), 0) AS donasi_keluar_aktual,
                       COALESCE((SELECT COUNT(*) FROM keuangan_transaksi WHERE donasi_id = d.id AND tipe = 'pemasukan'), 0) AS jumlah_donatur
                FROM donasi d
                LEFT JOIN keuangan_pos kp ON d.pos_id = kp.id
                ORDER BY d.id DESC
            ")->fetchAll();

            foreach ($donasiRekap as &$d) {
                $target      = (float) ($d['target_dana'] ?? 0);
                $terkumpul   = (float) ($d['donasi_masuk_aktual'] ?? $d['dana_terkumpul'] ?? 0);
                $tersalurkan = (float) ($d['donasi_keluar_aktual'] ?? $d['dana_tersalurkan'] ?? 0);
                $sisa        = max(0.0, $terkumpul - $tersalurkan);

                $d['target_dana']      = $target;
                $d['dana_terkumpul']   = $terkumpul;
                $d['dana_tersalurkan'] = $tersalurkan;
                $d['sisa_dana']        = $sisa;
                $d['persentase_dana']  = $target > 0 ? round(min(100, ($terkumpul / $target) * 100), 1) : 0.0;
                $d['jumlah_donatur']   = (int) ($d['jumlah_donatur'] ?? 0);

                $donasiSummary['total_program']++;
                if (($d['status'] ?? 'aktif') === 'aktif') {
                    $donasiSummary['program_aktif']++;
                }
                $donasiSummary['total_target']          += $target;
                $donasiSummary['total_terkumpul']       += $terkumpul;
                $donasiSummary['total_tersalurkan']     += $tersalurkan;
                $donasiSummary['total_sisa_siap_salur'] += $sisa;
            }
        } catch (Throwable $ignore) {}

        // 6. Statistik & Daftar Kegiatan (Kajian & Acara)
        $statKajian = $pdo->query("
            SELECT
                COUNT(*) AS total_kajian,
                COALESCE(SUM(CASE WHEN status = 'aktif' THEN 1 ELSE 0 END), 0) AS kajian_aktif
            FROM kajian
        ")->fetch();

        $kajianList = $pdo->query("
            SELECT id, judul, pemateri, kitab_atau_tema, tipe, tanggal, waktu_mulai, waktu_selesai, lokasi, status
            FROM kajian
            ORDER BY tanggal DESC, id DESC
            LIMIT 30
        ")->fetchAll();

        $statAcara = $pdo->query("
            SELECT
                COUNT(*) AS total_acara,
                COALESCE(SUM(CASE WHEN status = 'akan_datang' THEN 1 ELSE 0 END), 0) AS acara_mendatang,
                COALESCE(SUM(anggaran), 0) AS total_anggaran_acara
            FROM acara
        ")->fetch();

        $acaraList = $pdo->query("
            SELECT a.id, a.nama_acara, a.kategori, a.tanggal_mulai, a.waktu, a.lokasi, a.penanggung_jawab, a.anggaran, a.status,
                   kp.nama_pos
            FROM acara a
            LEFT JOIN keuangan_pos kp ON a.pos_id = kp.id
            ORDER BY a.tanggal_mulai DESC, a.id DESC
            LIMIT 30
        ")->fetchAll();

        // 7. Demografi & Rekapitulasi Data Jamaah, Mustahik, dan Yatim/Dhuafa
        $statJamaah = [
            'total_jamaah'     => 0,
            'total_takmir'     => 0,
            'total_jamaah_reg' => 0,
            'total_donatur'    => 0,
            'total_mustahik'   => 0,
            'total_yatim'      => 0,
            'total_anak'       => 0,
        ];
        $asnafList = [];
        $yatimOrtuList = [];
        $yatimPendidikanList = [];
        $jamaahList = [];

        try {
            $rowStat = $pdo->query("
                SELECT
                    COUNT(*) AS total_jamaah,
                    COALESCE(SUM(CASE WHEN status = 'takmir' THEN 1 ELSE 0 END), 0) AS total_takmir,
                    COALESCE(SUM(CASE WHEN status = 'jamaah' THEN 1 ELSE 0 END), 0) AS total_jamaah_reg,
                    COALESCE(SUM(CASE WHEN status = 'donatur' THEN 1 ELSE 0 END), 0) AS total_donatur,
                    COALESCE(SUM(CASE WHEN status = 'mustahik' THEN 1 ELSE 0 END), 0) AS total_mustahik,
                    COALESCE(SUM(CASE WHEN status IN ('yatim_dhuafa', 'yatim / dhuafa') THEN 1 ELSE 0 END), 0) AS total_yatim
                FROM jamaah
            ")->fetch();

            $totalAnak = (int) $pdo->query("SELECT COUNT(*) FROM jamaah_anak")->fetchColumn();

            $statJamaah = [
                'total_jamaah'     => (int) ($rowStat['total_jamaah'] ?? 0),
                'total_takmir'     => (int) ($rowStat['total_takmir'] ?? 0),
                'total_jamaah_reg' => (int) ($rowStat['total_jamaah_reg'] ?? 0),
                'total_donatur'    => (int) ($rowStat['total_donatur'] ?? 0),
                'total_mustahik'   => (int) ($rowStat['total_mustahik'] ?? 0),
                'total_yatim'      => (int) ($rowStat['total_yatim'] ?? 0),
                'total_anak'       => $totalAnak,
            ];

            $asnafList = $pdo->query("
                SELECT kategori_asnaf, COUNT(*) AS jumlah, COALESCE(SUM(jumlah_tanggungan), 0) AS total_tanggungan
                FROM jamaah
                WHERE status = 'mustahik' AND kategori_asnaf IS NOT NULL AND kategori_asnaf != ''
                GROUP BY kategori_asnaf
                ORDER BY jumlah DESC
            ")->fetchAll();

            $yatimOrtuList = $pdo->query("
                SELECT status_orang_tua, COUNT(*) AS jumlah
                FROM jamaah
                WHERE status IN ('yatim_dhuafa', 'yatim / dhuafa') AND status_orang_tua IS NOT NULL AND status_orang_tua != ''
                GROUP BY status_orang_tua
                ORDER BY jumlah DESC
            ")->fetchAll();

            $yatimPendidikanList = $pdo->query("
                SELECT pendidikan, COUNT(*) AS jumlah
                FROM jamaah
                WHERE status IN ('yatim_dhuafa', 'yatim / dhuafa') AND pendidikan IS NOT NULL AND pendidikan != ''
                GROUP BY pendidikan
                ORDER BY jumlah DESC
            ")->fetchAll();

            $jamaahList = $pdo->query("
                SELECT j.*,
                       (SELECT COUNT(*) FROM jamaah_anak WHERE jamaah_id = j.id) AS jumlah_anak
                FROM jamaah j
                ORDER BY CASE
                    WHEN j.status = 'mustahik' THEN 1
                    WHEN j.status IN ('yatim_dhuafa', 'yatim / dhuafa') THEN 2
                    WHEN j.status = 'donatur' THEN 3
                    WHEN j.status = 'takmir' THEN 4
                    ELSE 5
                END ASC, j.nama ASC
                LIMIT 100
            ")->fetchAll();
        } catch (Throwable $ignore) {}

        return [
            'periode_bulan' => $bulan,
            'tahun'         => $tahun,
            'keuangan' => [
                'saldo_kas_total'     => (float) $all['total_pemasukan'] - (float) $all['total_pengeluaran'],
                'saldo_awal_bulan'    => $saldoAwal,
                'pemasukan_bulan'     => $masukPeriode,
                'pengeluaran_bulan'   => $keluarPeriode,
                'surplus_defisit'     => $surplusDefisit,
                'saldo_akhir_bulan'   => $saldoAkhirPeriode,
                'jumlah_transaksi'    => (int) $periode['jumlah_transaksi'],
                'saldo_per_pos'       => $posRows,
                'rekap_per_kategori'  => $rekapKategori,
                'tren_bulanan'        => $trenBulanan,
                'transaksi_periode'   => $transaksiPeriode,
            ],
            'proyek'   => $proyekRekap,
            'donasi'   => [
                'ringkasan' => $donasiSummary,
                'items'     => $donasiRekap,
            ],
            'kegiatan' => [
                'kajian'      => $statKajian,
                'kajian_list' => $kajianList,
                'acara'       => $statAcara,
                'acara_list'  => $acaraList,
            ],
            'jamaah' => [
                'statistik'        => $statJamaah,
                'rekap_asnaf'      => $asnafList,
                'rekap_ortu_yatim' => $yatimOrtuList,
                'rekap_pendidikan' => $yatimPendidikanList,
                'items'            => $jamaahList,
            ],
        ];
    }

    public static function index(): void
    {
        JwtHelper::requirePermission('laporan', 'read');
        $pdo = Database::getConnection();
        $bulan = $_GET['bulan'] ?? date('Y-m');
        $data = self::collectReportData($pdo, (string) $bulan);
        Response::json($data);
    }

    /**
     * Export Laporan Lengkap ke format Microsoft Excel (.xlsx) asli (OpenXML Multi-Worksheet).
     * Mengembalikan JSON berisi base64 file .xlsx dan nama file agar dapat langsung disimpan di perangkat.
     */
    public static function exportExcel(): void
    {
        JwtHelper::requirePermission('laporan', 'read');
        $pdo = Database::getConnection();
        $bulan = (string) ($_GET['bulan'] ?? date('Y-m'));
        $data = self::collectReportData($pdo, $bulan);

        $keu = $data['keuangan'];
        $proyek = $data['proyek'];
        $donasi = $data['donasi']['items'];
        $donasiSum = $data['donasi']['ringkasan'];
        $kajianList = $data['kegiatan']['kajian_list'];
        $acaraList = $data['kegiatan']['acara_list'];

        // Sheet 1: Ringkasan Arus Kas, Saldo Per Pos Kas, & Rekap Kategori
        $sheet1 = [
            [['v' => 'LAPORAN REKAPITULASI MASJID AL-FALAH', 's' => 1]],
            [['v' => 'Periode Laporan: ' . $bulan, 's' => 2]],
            [],
            [['v' => 'A. NERACA ARUS KAS PERIODE ' . $bulan, 's' => 3], ['v' => 'NOMINAL (RP)', 's' => 3]],
            [['v' => 'Saldo Awal Bulan'], ['v' => $keu['saldo_awal_bulan'], 't' => 'n', 's' => 4]],
            [['v' => 'Total Pemasukan Bulan Ini'], ['v' => $keu['pemasukan_bulan'], 't' => 'n', 's' => 4]],
            [['v' => 'Total Pengeluaran Bulan Ini'], ['v' => $keu['pengeluaran_bulan'], 't' => 'n', 's' => 4]],
            [['v' => 'Surplus / Defisit Bulan Ini', 's' => 2], ['v' => $keu['surplus_defisit'], 't' => 'n', 's' => 5]],
            [['v' => 'Saldo Akhir Bulan (' . $bulan . ')', 's' => 2], ['v' => $keu['saldo_akhir_bulan'], 't' => 'n', 's' => 5]],
            [['v' => 'Total Saldo Kas Keseluruhan Saat Ini', 's' => 2], ['v' => $keu['saldo_kas_total'], 't' => 'n', 's' => 5]],
            [],
            [['v' => 'B. RINCIAN SALDO PER POS KAS', 's' => 3], ['v' => 'KODE KAS', 's' => 3], ['v' => 'TOTAL PEMASUKAN (RP)', 's' => 3], ['v' => 'TOTAL PENGELUARAN (RP)', 's' => 3], ['v' => 'SALDO AKHIR KAS (RP)', 's' => 3], ['v' => 'JML TRANSAKSI', 's' => 3]],
        ];

        foreach ($keu['saldo_per_pos'] as $pos) {
            $sheet1[] = [
                ['v' => (string) $pos['nama_pos']],
                ['v' => (string) ($pos['kode_pos'] ?? '-')],
                ['v' => (float) $pos['total_pemasukan'], 't' => 'n', 's' => 4],
                ['v' => (float) $pos['total_pengeluaran'], 't' => 'n', 's' => 4],
                ['v' => (float) $pos['saldo_pos'], 't' => 'n', 's' => 5],
                ['v' => (int) $pos['jumlah_transaksi'], 't' => 'n'],
            ];
        }

        $sheet1[] = [];
        $sheet1[] = [['v' => 'C. REKAPITULASI PER KATEGORI KAS (' . $bulan . ')', 's' => 3], ['v' => 'TIPE', 's' => 3], ['v' => 'JUMLAH TRANSAKSI', 's' => 3], ['v' => 'TOTAL NOMINAL (RP)', 's' => 3]];
        if (empty($keu['rekap_per_kategori'])) {
            $sheet1[] = [['v' => 'Tidak ada transaksi pada periode ini.']];
        } else {
            foreach ($keu['rekap_per_kategori'] as $rk) {
                $sheet1[] = [
                    ['v' => (string) $rk['nama_kategori']],
                    ['v' => strtoupper((string) $rk['tipe'])],
                    ['v' => (int) $rk['jumlah_item'], 't' => 'n'],
                    ['v' => (float) $rk['total_nominal'], 't' => 'n', 's' => 4],
                ];
            }
        }

        $sheet1[] = [];
        $sheet1[] = [['v' => 'D. TREN ARUS KAS BULANAN TAHUN ' . $data['tahun'], 's' => 3], ['v' => 'BULAN', 's' => 3], ['v' => 'PEMASUKAN (RP)', 's' => 3], ['v' => 'PENGELUARAN (RP)', 's' => 3], ['v' => 'SELISIH (RP)', 's' => 3]];
        foreach ($keu['tren_bulanan'] as $tb) {
            $masuk = (float) $tb['pemasukan'];
            $keluar = (float) $tb['pengeluaran'];
            $sheet1[] = [
                ['v' => (string) $tb['periode_bulan']],
                ['v' => (string) $tb['label_bulan']],
                ['v' => $masuk, 't' => 'n', 's' => 4],
                ['v' => $keluar, 't' => 'n', 's' => 4],
                ['v' => $masuk - $keluar, 't' => 'n', 's' => 4],
            ];
        }

        // Sheet 2: Rincian Mutasi Transaksi Bulan Terpilih
        $sheet2 = [
            [['v' => 'DAFTAR RINCIAN TRANSAKSI KEUANGAN PERIODE ' . $bulan, 's' => 1]],
            [],
            [
                ['v' => 'NO', 's' => 3],
                ['v' => 'TANGGAL', 's' => 3],
                ['v' => 'TIPE', 's' => 3],
                ['v' => 'POS KAS', 's' => 3],
                ['v' => 'KATEGORI', 's' => 3],
                ['v' => 'JUDUL / URAIAN', 's' => 3],
                ['v' => 'DONATUR / PENERIMA', 's' => 3],
                ['v' => 'METODE', 's' => 3],
                ['v' => 'NOMINAL (RP)', 's' => 3],
                ['v' => 'KETERANGAN', 's' => 3],
            ],
        ];
        if (empty($keu['transaksi_periode'])) {
            $sheet2[] = [['v' => 'Belum ada transaksi pada periode ' . $bulan]];
        } else {
            $no = 1;
            foreach ($keu['transaksi_periode'] as $t) {
                $sheet2[] = [
                    ['v' => $no++, 't' => 'n'],
                    ['v' => (string) ($t['tanggal'] ?? '-')],
                    ['v' => strtoupper((string) ($t['tipe'] ?? '-'))],
                    ['v' => (string) ($t['nama_pos'] ?? '-')],
                    ['v' => (string) ($t['nama_kategori'] ?? '-')],
                    ['v' => (string) ($t['judul'] ?? '-')],
                    ['v' => (string) ($t['donatur_atau_penerima'] ?? '-')],
                    ['v' => strtoupper((string) ($t['metode_pembayaran'] ?? 'TUNAI'))],
                    ['v' => (float) ($t['nominal'] ?? 0), 't' => 'n', 's' => 4],
                    ['v' => (string) ($t['keterangan'] ?? '')],
                ];
            }
        }

        // Sheet 3: Rekap Proyek Pembangunan & Galang Dana Sosial
        $sheet3 = [
            [['v' => 'REKAPITULASI PROYEK PEMBANGUNAN & GALANG DANA SOSIAL', 's' => 1]],
            [],
            [['v' => 'A. PROYEK & PEMBANGUNAN MASJID', 's' => 2]],
            [
                ['v' => 'NO', 's' => 3],
                ['v' => 'NAMA PROYEK', 's' => 3],
                ['v' => 'STATUS', 's' => 3],
                ['v' => 'KAS PENAMPUNG', 's' => 3],
                ['v' => 'TARGET DANA (RP)', 's' => 3],
                ['v' => 'DANA TERKUMPUL (RP)', 's' => 3],
                ['v' => 'BIAYA TERPAKAI (RP)', 's' => 3],
                ['v' => 'SISA DANA PROYEK (RP)', 's' => 3],
                ['v' => 'CAPAIAN DANA (%)', 's' => 3],
                ['v' => 'PROGRES WAKTU (%)', 's' => 3],
                ['v' => 'PERIODE', 's' => 3],
            ],
        ];
        if (empty($proyek)) {
            $sheet3[] = [['v' => 'Belum ada data proyek pembangunan.']];
        } else {
            $no = 1;
            foreach ($proyek as $p) {
                $sheet3[] = [
                    ['v' => $no++, 't' => 'n'],
                    ['v' => (string) ($p['nama_proyek'] ?? '-')],
                    ['v' => strtoupper((string) ($p['status'] ?? '-'))],
                    ['v' => (string) ($p['nama_pos'] ?? '-')],
                    ['v' => (float) ($p['target_dana'] ?? 0), 't' => 'n', 's' => 4],
                    ['v' => (float) ($p['dana_terkumpul'] ?? 0), 't' => 'n', 's' => 4],
                    ['v' => (float) ($p['realisasi_biaya_proyek'] ?? 0), 't' => 'n', 's' => 4],
                    ['v' => (float) ($p['sisa_dana_proyek'] ?? 0), 't' => 'n', 's' => 5],
                    ['v' => (float) ($p['persentase_dana'] ?? 0), 't' => 'n'],
                    ['v' => (int) ($p['persentase_pengerjaan'] ?? 0), 't' => 'n'],
                    ['v' => ($p['tanggal_mulai'] ?? '-') . ' s/d ' . ($p['target_selesai'] ?? '-')],
                ];
            }
        }

        $sheet3[] = [];
        $sheet3[] = [['v' => 'B. PROGRAM GALANG DANA & DONASI SOSIAL', 's' => 2]];
        $sheet3[] = [
            ['v' => 'Total Program: ' . $donasiSum['total_program']],
            ['v' => 'Total Terkumpul: Rp ' . number_format((float) $donasiSum['total_terkumpul'], 0, ',', '.')],
            ['v' => 'Total Tersalurkan: Rp ' . number_format((float) $donasiSum['total_tersalurkan'], 0, ',', '.')],
            ['v' => 'Siap Salur: Rp ' . number_format((float) $donasiSum['total_sisa_siap_salur'], 0, ',', '.')],
        ];
        $sheet3[] = [
            ['v' => 'NO', 's' => 3],
            ['v' => 'JUDUL GALANG DANA', 's' => 3],
            ['v' => 'KATEGORI', 's' => 3],
            ['v' => 'PENERIMA MANFAAT', 's' => 3],
            ['v' => 'KAS PENAMPUNG', 's' => 3],
            ['v' => 'TARGET DANA (RP)', 's' => 3],
            ['v' => 'DANA TERKUMPUL (RP)', 's' => 3],
            ['v' => 'DANA TERSALURKAN (RP)', 's' => 3],
            ['v' => 'SIAP SALUR (RP)', 's' => 3],
            ['v' => 'JML DONATUR', 's' => 3],
            ['v' => 'STATUS', 's' => 3],
        ];
        if (empty($donasi)) {
            $sheet3[] = [['v' => 'Belum ada program galang dana sosial.']];
        } else {
            $no = 1;
            foreach ($donasi as $d) {
                $sheet3[] = [
                    ['v' => $no++, 't' => 'n'],
                    ['v' => (string) ($d['judul'] ?? '-')],
                    ['v' => strtoupper((string) ($d['kategori'] ?? '-'))],
                    ['v' => (string) ($d['penerima_manfaat'] ?? '-')],
                    ['v' => (string) ($d['nama_pos'] ?? '-')],
                    ['v' => (float) ($d['target_dana'] ?? 0), 't' => 'n', 's' => 4],
                    ['v' => (float) ($d['dana_terkumpul'] ?? 0), 't' => 'n', 's' => 4],
                    ['v' => (float) ($d['dana_tersalurkan'] ?? 0), 't' => 'n', 's' => 4],
                    ['v' => (float) ($d['sisa_dana'] ?? 0), 't' => 'n', 's' => 5],
                    ['v' => (int) ($d['jumlah_donatur'] ?? 0), 't' => 'n'],
                    ['v' => strtoupper((string) ($d['status'] ?? 'AKTIF'))],
                ];
            }
        }

        // Sheet 4: Kegiatan Dakwah (Jadwal Kajian & Agenda Acara)
        $sheet4 = [
            [['v' => 'REKAPITULASI JADWAL KAJIAN & AGENDA ACARA MASJID', 's' => 1]],
            [],
            [['v' => 'A. DAFTAR JADWAL KAJIAN', 's' => 2]],
            [
                ['v' => 'NO', 's' => 3],
                ['v' => 'JUDUL KAJIAN', 's' => 3],
                ['v' => 'PEMATERI / USTADZ', 's' => 3],
                ['v' => 'KITAB / TEMA', 's' => 3],
                ['v' => 'JENIS KAJIAN', 's' => 3],
                ['v' => 'TANGGAL', 's' => 3],
                ['v' => 'WAKTU', 's' => 3],
                ['v' => 'LOKASI', 's' => 3],
                ['v' => 'STATUS', 's' => 3],
            ],
        ];
        if (empty($kajianList)) {
            $sheet4[] = [['v' => 'Belum ada jadwal kajian tercatat.']];
        } else {
            $no = 1;
            foreach ($kajianList as $k) {
                $sheet4[] = [
                    ['v' => $no++, 't' => 'n'],
                    ['v' => (string) ($k['judul'] ?? '-')],
                    ['v' => (string) ($k['pemateri'] ?? '-')],
                    ['v' => (string) ($k['kitab_atau_tema'] ?? '-')],
                    ['v' => (string) ($k['tipe'] ?? '-')],
                    ['v' => (string) ($k['tanggal'] ?? '-')],
                    ['v' => ($k['waktu_mulai'] ?? '-') . ' - ' . ($k['waktu_selesai'] ?? '-')],
                    ['v' => (string) ($k['lokasi'] ?? '-')],
                    ['v' => strtoupper((string) ($k['status'] ?? 'AKTIF'))],
                ];
            }
        }

        $sheet4[] = [];
        $sheet4[] = [['v' => 'B. DAFTAR AGENDA ACARA MASJID', 's' => 2]];
        $sheet4[] = [
            ['v' => 'NO', 's' => 3],
            ['v' => 'NAMA ACARA', 's' => 3],
            ['v' => 'KATEGORI', 's' => 3],
            ['v' => 'TANGGAL MULAI', 's' => 3],
            ['v' => 'WAKTU', 's' => 3],
            ['v' => 'LOKASI', 's' => 3],
            ['v' => 'PENANGGUNG JAWAB', 's' => 3],
            ['v' => 'SUMBER KAS', 's' => 3],
            ['v' => 'ANGGARAN (RP)', 's' => 3],
            ['v' => 'STATUS', 's' => 3],
        ];
        if (empty($acaraList)) {
            $sheet4[] = [['v' => 'Belum ada agenda acara tercatat.']];
        } else {
            $no = 1;
            foreach ($acaraList as $ac) {
                $sheet4[] = [
                    ['v' => $no++, 't' => 'n'],
                    ['v' => (string) ($ac['nama_acara'] ?? '-')],
                    ['v' => strtoupper((string) ($ac['kategori'] ?? '-'))],
                    ['v' => (string) ($ac['tanggal_mulai'] ?? '-')],
                    ['v' => (string) ($ac['waktu'] ?? '-')],
                    ['v' => (string) ($ac['lokasi'] ?? '-')],
                    ['v' => (string) ($ac['penanggung_jawab'] ?? '-')],
                    ['v' => (string) ($ac['nama_pos'] ?? '-')],
                    ['v' => (float) ($ac['anggaran'] ?? 0), 't' => 'n', 's' => 4],
                    ['v' => strtoupper((string) ($ac['status'] ?? '-'))],
                ];
            }
        }

        // Sheet 5: Data Demografi Jamaah, Mustahik & Yatim Dhuafa
        $sheet5 = [
            [['v' => 'REKAPITULASI DATA JAMAAH, MUSTAHIK & YATIM DHUAFA', 's' => 1]],
            [],
            [['v' => 'A. RINGKASAN DEMOGRAFI JAMAAH', 's' => 2]],
            [
                ['v' => 'Total Jamaah Terdata: ' . ($data['jamaah']['statistik']['total_jamaah'] ?? 0)],
                ['v' => 'Mustahik: ' . ($data['jamaah']['statistik']['total_mustahik'] ?? 0)],
                ['v' => 'Yatim / Dhuafa: ' . ($data['jamaah']['statistik']['total_yatim'] ?? 0)],
                ['v' => 'Donatur: ' . ($data['jamaah']['statistik']['total_donatur'] ?? 0)],
                ['v' => 'Takmir: ' . ($data['jamaah']['statistik']['total_takmir'] ?? 0)],
                ['v' => 'Total Anak Terdaftar: ' . ($data['jamaah']['statistik']['total_anak'] ?? 0)],
            ],
            [],
            [['v' => 'B. REKAPITULASI ASNAF MUSTAHIK', 's' => 2]],
            [
                ['v' => 'NO', 's' => 3],
                ['v' => 'KATEGORI ASNAF', 's' => 3],
                ['v' => 'JUMLAH MUSTAHIK', 's' => 3],
                ['v' => 'TOTAL TANGGUNGAN (JIWA)', 's' => 3],
            ],
        ];

        if (empty($data['jamaah']['rekap_asnaf'])) {
            $sheet5[] = [['v' => 'Belum ada data mustahik per asnaf.']];
        } else {
            $no = 1;
            foreach ($data['jamaah']['rekap_asnaf'] as $as) {
                $sheet5[] = [
                    ['v' => $no++, 't' => 'n'],
                    ['v' => (string) ($as['kategori_asnaf'] ?? '-')],
                    ['v' => (int) ($as['jumlah'] ?? 0), 't' => 'n'],
                    ['v' => (int) ($as['total_tanggungan'] ?? 0), 't' => 'n'],
                ];
            }
        }

        $sheet5[] = [];
        $sheet5[] = [['v' => 'C. DAFTAR RINCIAN DATA JAMAAH & MUSTAHIK', 's' => 2]];
        $sheet5[] = [
            ['v' => 'NO', 's' => 3],
            ['v' => 'NAMA LENGKAP', 's' => 3],
            ['v' => 'STATUS', 's' => 3],
            ['v' => 'NO. TELEPON', 's' => 3],
            ['v' => 'ALAMAT', 's' => 3],
            ['v' => 'PEKERJAAN', 's' => 3],
            ['v' => 'ASNAF (MUSTAHIK)', 's' => 3],
            ['v' => 'PENGHASILAN MIN (RP)', 's' => 3],
            ['v' => 'PENGHASILAN MAX (RP)', 's' => 3],
            ['v' => 'TANGGUNGAN', 's' => 3],
            ['v' => 'BANTUAN PEMERINTAH', 's' => 3],
            ['v' => 'STATUS ORANG TUA', 's' => 3],
            ['v' => 'PENDIDIKAN', 's' => 3],
            ['v' => 'KEBUTUHAN / KONDISI', 's' => 3],
            ['v' => 'JML ANAK', 's' => 3],
        ];

        if (empty($data['jamaah']['items'])) {
            $sheet5[] = [['v' => 'Belum ada data jamaah tercatat.']];
        } else {
            $no = 1;
            foreach ($data['jamaah']['items'] as $jm) {
                $keb = $jm['kebutuhan_utama'] ?? $jm['kondisi_khusus'] ?? '-';
                $sheet5[] = [
                    ['v' => $no++, 't' => 'n'],
                    ['v' => (string) ($jm['nama'] ?? '-')],
                    ['v' => strtoupper((string) ($jm['status'] ?? '-'))],
                    ['v' => (string) ($jm['no_hp'] ?? '-')],
                    ['v' => (string) ($jm['alamat'] ?? '-')],
                    ['v' => (string) ($jm['pekerjaan'] ?? '-')],
                    ['v' => (string) ($jm['kategori_asnaf'] ?? '-')],
                    ['v' => (float) ($jm['penghasilan_min'] ?? 0), 't' => 'n', 's' => 4],
                    ['v' => (float) ($jm['penghasilan_max'] ?? 0), 't' => 'n', 's' => 4],
                    ['v' => (int) ($jm['jumlah_tanggungan'] ?? 0), 't' => 'n'],
                    ['v' => (string) ($jm['bantuan_pemerintah'] ?? '-')],
                    ['v' => (string) ($jm['status_orang_tua'] ?? '-')],
                    ['v' => (string) ($jm['pendidikan'] ?? '-')],
                    ['v' => (string) $keb],
                    ['v' => (int) ($jm['jumlah_anak'] ?? 0), 't' => 'n'],
                ];
            }
        }

        $xlsxBinary = self::buildXlsx([
            '1. Ringkasan & Kas' => $sheet1,
            '2. Mutasi Transaksi' => $sheet2,
            '3. Proyek & Donasi' => $sheet3,
            '4. Kajian & Acara' => $sheet4,
            '5. Data Jamaah' => $sheet5,
        ]);

        $filename = 'Laporan_Masjid_AlFalah_' . $bulan . '.xlsx';

        Response::json([
            'filename'    => $filename,
            'mime_type'   => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            'file_base64' => base64_encode($xlsxBinary),
        ], 'File Excel berhasil dibuat.');
    }

    /**
     * Generator native OpenXML (.xlsx) multi-sheet menggunakan ZipArchive.
     */
    private static function buildXlsx(array $sheets): string
    {
        $tmpFile = tempnam(sys_get_temp_dir(), 'alfalah_xlsx_');
        $zip = new ZipArchive();
        if ($zip->open($tmpFile, ZipArchive::OVERWRITE) !== true) {
            Response::error('Gagal membuat arsip Excel.', 500);
        }

        $sheetNames = array_keys($sheets);
        $sheetCount = count($sheetNames);

        // 1. [Content_Types].xml
        $overrideSheets = '';
        for ($i = 1; $i <= $sheetCount; $i++) {
            $overrideSheets .= '<Override PartName="/xl/worksheets/sheet' . $i . '.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>';
        }
        $contentTypes = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            . '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
            . '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
            . '<Default Extension="xml" ContentType="application/xml"/>'
            . '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
            . '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
            . $overrideSheets
            . '</Types>';
        $zip->addFromString('[Content_Types].xml', $contentTypes);

        // 2. _rels/.rels
        $rels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            . '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            . '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
            . '</Relationships>';
        $zip->addFromString('_rels/.rels', $rels);

        // 3. xl/workbook.xml & xl/_rels/workbook.xml.rels
        $sheetsXml = '';
        $wbRelsXml = '';
        for ($i = 1; $i <= $sheetCount; $i++) {
            $safeName = htmlspecialchars($sheetNames[$i - 1], ENT_XML1 | ENT_QUOTES, 'UTF-8');
            $sheetsXml .= '<sheet name="' . $safeName . '" sheetId="' . $i . '" r:id="rId' . $i . '"/>';
            $wbRelsXml .= '<Relationship Id="rId' . $i . '" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet' . $i . '.xml"/>';
        }
        $styleRelId = $sheetCount + 1;
        $wbRelsXml .= '<Relationship Id="rId' . $styleRelId . '" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>';

        $workbookXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            . '<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
            . '<sheets>' . $sheetsXml . '</sheets>'
            . '</workbook>';
        $zip->addFromString('xl/workbook.xml', $workbookXml);

        $workbookRels = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            . '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
            . $wbRelsXml
            . '</Relationships>';
        $zip->addFromString('xl/_rels/workbook.xml.rels', $workbookRels);

        // 4. xl/styles.xml
        // Style index (s):
        // 0 = Normal
        // 1 = Judul Utama (Bold 14pt, Hijau Masjid)
        // 2 = Subjudul / Bold Text (Bold 11pt)
        // 3 = Table Header (Bold Putih di atas Latar Hijau #065F46 + Border)
        // 4 = Format Angka / Rupiah (#,##0)
        // 5 = Format Angka Bold (#,##0 Bold)
        $stylesXml = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            . '<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
            . '<numFmts count="1">'
            . '<numFmt numFmtId="164" formatCode="#,##0"/>'
            . '</numFmts>'
            . '<fonts count="4">'
            . '<font><sz val="11"/><name val="Calibri"/></font>'
            . '<font><b/><sz val="14"/><color rgb="FF065F46"/><name val="Calibri"/></font>'
            . '<font><b/><sz val="11"/><name val="Calibri"/></font>'
            . '<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/></font>'
            . '</fonts>'
            . '<fills count="3">'
            . '<fill><patternFill patternType="none"/></fill>'
            . '<fill><patternFill patternType="gray125"/></fill>'
            . '<fill><patternFill patternType="solid"><fgColor rgb="FF065F46"/><bgColor indexed="64"/></patternFill></fill>'
            . '</fills>'
            . '<borders count="2">'
            . '<border><left/><right/><top/><bottom/><diagonal/></border>'
            . '<border>'
            . '<left style="thin"><color rgb="FFCBD5E1"/></left>'
            . '<right style="thin"><color rgb="FFCBD5E1"/></right>'
            . '<top style="thin"><color rgb="FFCBD5E1"/></top>'
            . '<bottom style="thin"><color rgb="FFCBD5E1"/></bottom>'
            . '<diagonal/>'
            . '</border>'
            . '</borders>'
            . '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
            . '<cellXfs count="6">'
            . '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
            . '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
            . '<xf numFmtId="0" fontId="2" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
            . '<xf numFmtId="0" fontId="3" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1"/>'
            . '<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
            . '<xf numFmtId="164" fontId="2" fillId="0" borderId="0" xfId="0" applyNumberFormat="1" applyFont="1"/>'
            . '</cellXfs>'
            . '</styleSheet>';
        $zip->addFromString('xl/styles.xml', $stylesXml);

        // 5. Worksheets
        $sheetIdx = 1;
        foreach ($sheets as $rows) {
            $zip->addFromString('xl/worksheets/sheet' . $sheetIdx . '.xml', self::buildWorksheetXml($rows));
            $sheetIdx++;
        }

        $zip->close();
        $binary = (string) file_get_contents($tmpFile);
        @unlink($tmpFile);
        return $binary;
    }

    private static function colLetter(int $colIndex): string
    {
        $letter = '';
        while ($colIndex >= 0) {
            $letter = chr($colIndex % 26 + 65) . $letter;
            $colIndex = intdiv($colIndex, 26) - 1;
        }
        return $letter;
    }

    private static function buildWorksheetXml(array $rows): string
    {
        $colMaxLen = [];
        $rowsXml = '';
        $rIdx = 1;

        foreach ($rows as $row) {
            if (empty($row)) {
                $rIdx++;
                continue;
            }
            $cellsXml = '';
            $cIdx = 0;
            foreach ($row as $cell) {
                $colRef = self::colLetter($cIdx) . $rIdx;
                $val = $cell['v'] ?? '';
                $type = $cell['t'] ?? 's';
                $style = isset($cell['s']) ? ' s="' . (int) $cell['s'] . '"' : '';

                $strLen = strlen((string) $val);
                if (!isset($colMaxLen[$cIdx]) || $strLen > $colMaxLen[$cIdx]) {
                    $colMaxLen[$cIdx] = $strLen;
                }

                if ($type === 'n' && is_numeric($val)) {
                    $cellsXml .= '<c r="' . $colRef . '"' . $style . '><v>' . $val . '</v></c>';
                } else {
                    $safeVal = htmlspecialchars((string) $val, ENT_XML1 | ENT_QUOTES, 'UTF-8');
                    $cellsXml .= '<c r="' . $colRef . '" t="inlineStr"' . $style . '><is><t>' . $safeVal . '</t></is></c>';
                }
                $cIdx++;
            }
            $rowsXml .= '<row r="' . $rIdx . '">' . $cellsXml . '</row>';
            $rIdx++;
        }

        $colsXml = '';
        if (!empty($colMaxLen)) {
            $colsXml .= '<cols>';
            foreach ($colMaxLen as $cIdx => $len) {
                $colNum = $cIdx + 1;
                $width = max(12, min(42, $len + 5));
                $colsXml .= '<col min="' . $colNum . '" max="' . $colNum . '" width="' . $width . '" customWidth="1"/>';
            }
            $colsXml .= '</cols>';
        }

        return '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
            . '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
            . $colsXml
            . '<sheetData>' . $rowsXml . '</sheetData>'
            . '</worksheet>';
    }
}
