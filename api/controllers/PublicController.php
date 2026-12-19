<?php
declare(strict_types=1);

class PublicController
{
    /**
     * Endpoint publik read-only untuk Website Masjid (tanpa data sensitif users/jamaah/tv_devices).
     */
    public static function overview(): void
    {
        $pdo = Database::getConnection();
        $bulan = isset($_GET['bulan']) && preg_match('/^\d{4}-\d{2}$/', (string) $_GET['bulan'])
            ? (string) $_GET['bulan']
            : date('Y-m');

        // 1. Profil Masjid
        $masjid = $pdo->query('SELECT * FROM masjid_profile WHERE id = 1 LIMIT 1')->fetch() ?: [];
        $masjid['has_qris'] = !empty($masjid['qris_data']) ? 1 : 0;
        unset($masjid['qris_data']);

        // 2. Jadwal Sholat Hari Ini
        $wsCfg = $pdo->query('SELECT * FROM waktu_sholat_config WHERE id = 1 LIMIT 1')->fetch() ?: [];
        $waktuSholat = $wsCfg ? PrayerTimeCalculator::getTodaySchedule($wsCfg) : [];

        // 3. Banner Aktif
        $banners = $pdo->query('
            SELECT id, urutan, status, tampil_di_tv, updated_at
            FROM banners
            WHERE status = "aktif"
            ORDER BY urutan ASC, id DESC
        ')->fetchAll();

        // 4. Program Donasi & Proyek Pembangunan
        $donasi = $pdo->query('
            SELECT id, judul, kategori, penerima_manfaat, target_dana, dana_terkumpul, dana_tersalurkan, cerita, status, batas_waktu,
                   IF(image_data IS NOT NULL AND image_data != "", 1, 0) AS has_image, updated_at
            FROM donasi
            WHERE status IN ("aktif", "berjalan")
            ORDER BY id DESC
        ')->fetchAll();

        $proyek = $pdo->query('
            SELECT id, nama_proyek, deskripsi, target_dana, dana_terkumpul, persentase_fisik, penanggung_jawab, status, target_selesai,
                   IF(image_data IS NOT NULL AND image_data != "", 1, 0) AS has_image, updated_at
            FROM proyek
            WHERE status != "dibatalkan"
            ORDER BY id DESC
        ')->fetchAll();

        // 5. Kajian & Acara
        $kajian = $pdo->query('
            SELECT id, judul, pemateri, kitab_atau_tema, tipe, hari_rutin, tanggal, waktu_mulai, waktu_selesai, lokasi, deskripsi,
                   IF(image_data IS NOT NULL AND image_data != "", 1, 0) AS has_image, updated_at
            FROM kajian
            WHERE status = "aktif"
            ORDER BY id DESC
        ')->fetchAll();

        $acara = $pdo->query('
            SELECT id, nama_acara, kategori, tanggal_mulai, tanggal_selesai, waktu, lokasi, deskripsi, status,
                   IF(image_data IS NOT NULL AND image_data != "", 1, 0) AS has_image, updated_at
            FROM acara
            WHERE status != "dibatalkan"
            ORDER BY tanggal_mulai ASC, id DESC
        ')->fetchAll();

        // 6. Ringkasan Keuangan Publik (periode bulan terpilih + saldo kas total + per pos + mutasi terbaru)
        $all = $pdo->query('
            SELECT
                COALESCE(SUM(CASE WHEN tipe = "pemasukan" THEN nominal ELSE 0 END), 0) AS total_pemasukan,
                COALESCE(SUM(CASE WHEN tipe = "pengeluaran" THEN nominal ELSE 0 END), 0) AS total_pengeluaran
            FROM keuangan_transaksi
        ')->fetch();

        $stmtAwal = $pdo->prepare('
            SELECT COALESCE(SUM(CASE WHEN tipe = "pemasukan" THEN nominal ELSE -nominal END), 0)
            FROM keuangan_transaksi
            WHERE DATE_FORMAT(tanggal, "%Y-%m") < :bulan
        ');
        $stmtAwal->execute(['bulan' => $bulan]);
        $saldoAwal = (float) $stmtAwal->fetchColumn();

        $stmtPer = $pdo->prepare('
            SELECT
                COALESCE(SUM(CASE WHEN tipe = "pemasukan" THEN nominal ELSE 0 END), 0) AS pemasukan_bulan,
                COALESCE(SUM(CASE WHEN tipe = "pengeluaran" THEN nominal ELSE 0 END), 0) AS pengeluaran_bulan
            FROM keuangan_transaksi
            WHERE DATE_FORMAT(tanggal, "%Y-%m") = :bulan
        ');
        $stmtPer->execute(['bulan' => $bulan]);
        $per = $stmtPer->fetch() ?: ['pemasukan_bulan' => 0, 'pengeluaran_bulan' => 0];

        $pemasukanBulan = (float) $per['pemasukan_bulan'];
        $pengeluaranBulan = (float) $per['pengeluaran_bulan'];

        $perPos = $pdo->query('
            SELECT p.nama_pos,
                COALESCE(SUM(CASE WHEN t.tipe = "pemasukan" THEN t.nominal ELSE 0 END), 0) AS total_pemasukan,
                COALESCE(SUM(CASE WHEN t.tipe = "pengeluaran" THEN t.nominal ELSE 0 END), 0) AS total_pengeluaran,
                COALESCE(SUM(CASE WHEN t.tipe = "pemasukan" THEN t.nominal ELSE -t.nominal END), 0) AS saldo_pos
            FROM keuangan_pos p
            LEFT JOIN keuangan_transaksi t ON t.pos_id = p.id
            GROUP BY p.id
            ORDER BY p.id ASC
        ')->fetchAll();

        $stmtTx = $pdo->prepare('
            SELECT t.id, t.tipe, t.judul, t.nominal, t.tanggal, t.metode_pembayaran, p.nama_pos
            FROM keuangan_transaksi t
            LEFT JOIN keuangan_pos p ON t.pos_id = p.id
            WHERE DATE_FORMAT(t.tanggal, "%Y-%m") = :bulan
            ORDER BY t.tanggal DESC, t.id DESC
            LIMIT 40
        ');
        $stmtTx->execute(['bulan' => $bulan]);
        $transaksi = $stmtTx->fetchAll();

        Response::json([
            'masjid'       => $masjid,
            'waktu_sholat' => $waktuSholat,
            'banners'      => $banners,
            'donasi'       => $donasi,
            'proyek'       => $proyek,
            'kajian'       => $kajian,
            'acara'        => $acara,
            'keuangan'     => [
                'periode_bulan'     => $bulan,
                'saldo_kas_total'   => (float) $all['total_pemasukan'] - (float) $all['total_pengeluaran'],
                'saldo_awal_bulan'  => $saldoAwal,
                'pemasukan_bulan'   => $pemasukanBulan,
                'pengeluaran_bulan' => $pengeluaranBulan,
                'saldo_akhir_bulan' => $saldoAwal + $pemasukanBulan - $pengeluaranBulan,
                'saldo_per_pos'     => $perPos,
                'transaksi'         => $transaksi,
            ],
        ]);
    }
}
