<?php
declare(strict_types=1);

class DonasiController
{
    /**
     * Sinkronisasi ulang nilai dana_terkumpul dan dana_tersalurkan pada tabel donasi
     * berdasarkan mutasi nyata di tabel keuangan_transaksi.
     */
    public static function syncSaldoDonasi(PDO $pdo, int $donasiId): void
    {
        $stmt = $pdo->prepare('
            SELECT
                COALESCE(SUM(CASE WHEN tipe = "pemasukan" THEN nominal ELSE 0 END), 0) AS terkumpul,
                COALESCE(SUM(CASE WHEN tipe = "pengeluaran" THEN nominal ELSE 0 END), 0) AS tersalurkan
            FROM keuangan_transaksi
            WHERE donasi_id = :did
        ');
        $stmt->execute(['did' => $donasiId]);
        $sum = $stmt->fetch();

        $terkumpul = (float) ($sum['terkumpul'] ?? 0);
        $tersalurkan = (float) ($sum['tersalurkan'] ?? 0);

        $upd = $pdo->prepare('
            UPDATE donasi
            SET dana_terkumpul = :terkumpul,
                dana_tersalurkan = :tersalurkan
            WHERE id = :id
        ');
        $upd->execute([
            'terkumpul'   => $terkumpul,
            'tersalurkan' => $tersalurkan,
            'id'          => $donasiId,
        ]);
    }

    /**
     * Format satu baris data donasi beserta kalkulasi persentase, sisa dana, dan sisa hari.
     */
    private static function enrichRow(array $row): array
    {
        $target      = (float) ($row['target_dana'] ?? 0);
        $terkumpul   = (float) ($row['donasi_masuk_aktual'] ?? $row['dana_terkumpul'] ?? 0);
        $tersalurkan = (float) ($row['donasi_keluar_aktual'] ?? $row['dana_tersalurkan'] ?? 0);

        $row['target_dana']      = $target;
        $row['dana_terkumpul']   = $terkumpul;
        $row['dana_tersalurkan'] = $tersalurkan;
        $row['sisa_dana']        = max(0.0, $terkumpul - $tersalurkan);
        $row['kekurangan_dana']  = max(0.0, $target - $terkumpul);
        $row['persentase_dana']  = $target > 0 ? round(min(100, ($terkumpul / $target) * 100), 1) : 0.0;
        $row['jumlah_donatur']   = (int) ($row['jumlah_donatur'] ?? 0);

        // Hitung sisa hari jika batas_waktu diisi
        $sisaHari = null;
        if (!empty($row['batas_waktu'])) {
            try {
                $now = new DateTime(date('Y-m-d'));
                $batas = new DateTime((string) $row['batas_waktu']);
                if ($batas < $now) {
                    $sisaHari = 0;
                } else {
                    $sisaHari = (int) $now->diff($batas)->days;
                }
            } catch (Throwable $ignore) {
                $sisaHari = null;
            }
        }
        $row['sisa_hari'] = $sisaHari;

        return $row;
    }

    public static function index(): void
    {
        JwtHelper::requirePermission('donasi', 'read');
        $pdo = Database::getConnection();

        $rows = $pdo->query('
            SELECT d.*,
                   p.nama_pos, p.kode_pos,
                   j.nama AS jamaah_nama, j.status AS jamaah_status, j.kategori_asnaf AS jamaah_kategori_asnaf, j.no_hp AS jamaah_no_hp,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE donasi_id = d.id AND tipe = "pemasukan"), 0) AS donasi_masuk_aktual,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE donasi_id = d.id AND tipe = "pengeluaran"), 0) AS donasi_keluar_aktual,
                   COALESCE((SELECT COUNT(*) FROM keuangan_transaksi WHERE donasi_id = d.id AND tipe = "pemasukan"), 0) AS jumlah_donatur
            FROM donasi d
            LEFT JOIN keuangan_pos p ON d.pos_id = p.id
            LEFT JOIN jamaah j ON d.jamaah_id = j.id
            ORDER BY d.id DESC
        ')->fetchAll();

        foreach ($rows as &$r) {
            $r = self::enrichRow($r);
        }

        Response::json(ImageHelper::sanitizeRows($rows));
    }

    public static function store(): void
    {
        JwtHelper::requirePermission('donasi', 'create');
        $body = Response::getJsonBody();

        $judul           = trim((string) ($body['judul'] ?? ''));
        $kategori        = trim((string) ($body['kategori'] ?? ''));
        $penerimaManfaat = trim((string) ($body['penerima_manfaat'] ?? ''));
        $jamaahId        = !empty($body['jamaah_id']) ? (int) $body['jamaah_id'] : null;
        $tanggalMulai    = trim((string) ($body['tanggal_mulai'] ?? ''));
        $targetDana      = (float) ($body['target_dana'] ?? 0);
        $posId           = !empty($body['pos_id']) ? (int) $body['pos_id'] : null;

        if ($judul === '' || $kategori === '' || $penerimaManfaat === '' || $tanggalMulai === '' || $targetDana <= 0 || $posId === null) {
            Response::error('Judul galang dana, kategori, penerima manfaat, tanggal mulai, target dana (> 0), dan kas penampung wajib diisi.', 422);
        }

        $pdo = Database::getConnection();
        $stmt = $pdo->prepare('
            INSERT INTO donasi
                (judul, kategori, penerima_manfaat, jamaah_id, penanggung_jawab, target_dana, dana_terkumpul, dana_tersalurkan, pos_id, tanggal_mulai, batas_waktu, cerita, status, tampil_di_tv)
            VALUES
                (:judul, :kategori, :penerima_manfaat, :jamaah_id, :penanggung_jawab, :target_dana, 0, 0, :pos_id, :tanggal_mulai, :batas_waktu, :cerita, :status, :tampil_di_tv)
        ');
        $stmt->execute([
            'judul'            => $judul,
            'kategori'         => $kategori,
            'penerima_manfaat' => $penerimaManfaat,
            'jamaah_id'        => $jamaahId,
            'penanggung_jawab' => !empty($body['penanggung_jawab']) ? trim((string) $body['penanggung_jawab']) : null,
            'target_dana'      => $targetDana,
            'pos_id'           => $posId,
            'tanggal_mulai'    => $tanggalMulai,
            'batas_waktu'      => !empty($body['batas_waktu']) ? trim((string) $body['batas_waktu']) : null,
            'cerita'           => !empty($body['cerita']) ? trim((string) $body['cerita']) : null,
            'status'           => !empty($body['status']) ? trim((string) $body['status']) : 'aktif',
            'tampil_di_tv'     => isset($body['tampil_di_tv']) ? (int) $body['tampil_di_tv'] : 1,
        ]);

        $id = (int) $pdo->lastInsertId();
        ImageHelper::handleUpload($pdo, 'donasi', $id, $body);
        $row = $pdo->query("
            SELECT d.*, p.nama_pos, p.kode_pos,
                   j.nama AS jamaah_nama, j.status AS jamaah_status, j.kategori_asnaf AS jamaah_kategori_asnaf, j.no_hp AS jamaah_no_hp,
                   0 AS donasi_masuk_aktual, 0 AS donasi_keluar_aktual, 0 AS jumlah_donatur
            FROM donasi d
            LEFT JOIN keuangan_pos p ON d.pos_id = p.id
            LEFT JOIN jamaah j ON d.jamaah_id = j.id
            WHERE d.id = $id
        ")->fetch();

        Response::json(ImageHelper::sanitizeRows([self::enrichRow($row)])[0], 'Program galang dana berhasil dibuat.', 201);
    }

    public static function update(int $id): void
    {
        JwtHelper::requirePermission('donasi', 'update');
        $body = Response::getJsonBody();
        $pdo = Database::getConnection();

        $oldStmt = $pdo->prepare('SELECT * FROM donasi WHERE id = :id LIMIT 1');
        $oldStmt->execute(['id' => $id]);
        $old = $oldStmt->fetch();
        if (!$old) {
            Response::error('Program galang dana tidak ditemukan.', 404);
        }

        $fields = [
            'judul', 'kategori', 'penerima_manfaat', 'jamaah_id', 'penanggung_jawab',
            'target_dana', 'pos_id', 'tanggal_mulai', 'batas_waktu',
            'cerita', 'status', 'tampil_di_tv'
        ];
        $sets = [];
        $params = ['id' => $id];

        foreach ($fields as $f) {
            if (array_key_exists($f, $body)) {
                $sets[] = "`$f` = :$f";
                $val = $body[$f];
                if ($f === 'batas_waktu' && ($val === '' || $val === null)) {
                    $val = null;
                }
                if ($f === 'jamaah_id' && ($val === '' || $val === null || $val === 0 || $val === '0')) {
                    $val = null;
                }
                $params[$f] = $val;
            }
        }

        if (!empty($sets)) {
            $stmt = $pdo->prepare('UPDATE donasi SET ' . implode(', ', $sets) . ' WHERE id = :id');
            $stmt->execute($params);
        }

        // Jika pos_id diubah, sinkronkan pos_id pada transaksi keuangan terkait
        if (array_key_exists('pos_id', $body) && !empty($body['pos_id'])) {
            $pdo->prepare('UPDATE keuangan_transaksi SET pos_id = :pid WHERE donasi_id = :did')
                ->execute(['pid' => (int) $body['pos_id'], 'did' => $id]);
        }

        self::syncSaldoDonasi($pdo, $id);

        ImageHelper::handleUpload($pdo, 'donasi', $id, $body);
        $row = $pdo->query("
            SELECT d.*, p.nama_pos, p.kode_pos,
                   j.nama AS jamaah_nama, j.status AS jamaah_status, j.kategori_asnaf AS jamaah_kategori_asnaf, j.no_hp AS jamaah_no_hp,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE donasi_id = d.id AND tipe = 'pemasukan'), 0) AS donasi_masuk_aktual,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE donasi_id = d.id AND tipe = 'pengeluaran'), 0) AS donasi_keluar_aktual,
                   COALESCE((SELECT COUNT(*) FROM keuangan_transaksi WHERE donasi_id = d.id AND tipe = 'pemasukan'), 0) AS jumlah_donatur
            FROM donasi d
            LEFT JOIN keuangan_pos p ON d.pos_id = p.id
            LEFT JOIN jamaah j ON d.jamaah_id = j.id
            WHERE d.id = $id
        ")->fetch();

        Response::json(ImageHelper::sanitizeRows([self::enrichRow($row)])[0], 'Program galang dana berhasil diperbarui.');
    }

    public static function destroy(int $id): void
    {
        JwtHelper::requirePermission('donasi', 'delete');
        $pdo = Database::getConnection();

        // Hapus transaksi donasi terkait di keuangan
        $pdo->prepare('DELETE FROM keuangan_transaksi WHERE donasi_id = :id')->execute(['id' => $id]);

        $stmt = $pdo->prepare('DELETE FROM donasi WHERE id = :id');
        $stmt->execute(['id' => $id]);

        Response::json(['id' => $id], 'Program galang dana beserta riwayat mutasinya berhasil dihapus.');
    }

    /**
     * Daftar riwayat donatur (pemasukan) dan penyaluran (pengeluaran) untuk suatu program galang dana.
     */
    public static function mutasi(int $id): void
    {
        JwtHelper::requirePermission('donasi', 'read');
        $pdo = Database::getConnection();

        $stmt = $pdo->prepare('
            SELECT t.*, k.nama_kategori, p.nama_pos, p.kode_pos
            FROM keuangan_transaksi t
            LEFT JOIN keuangan_kategori k ON t.kategori_id = k.id
            LEFT JOIN keuangan_pos p ON t.pos_id = p.id
            WHERE t.donasi_id = :id
            ORDER BY t.tanggal DESC, t.id DESC
        ');
        $stmt->execute(['id' => $id]);
        Response::json($stmt->fetchAll());
    }

    /**
     * Catat Donasi Masuk (pemasukan) atau Penyaluran Bantuan (pengeluaran) langsung dari modul Galang Dana
     * dan otomatis tersinkron ke Kas pada Modul Keuangan.
     */
    public static function catatTransaksi(int $id): void
    {
        $user = JwtHelper::requirePermission('donasi', 'update');
        $body = Response::getJsonBody();
        $pdo = Database::getConnection();

        $stmtD = $pdo->prepare('
            SELECT d.*,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE donasi_id = d.id AND tipe = "pemasukan"), 0) AS donasi_masuk_aktual,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE donasi_id = d.id AND tipe = "pengeluaran"), 0) AS donasi_keluar_aktual
            FROM donasi d
            WHERE d.id = :id LIMIT 1
        ');
        $stmtD->execute(['id' => $id]);
        $donasi = $stmtD->fetch();
        if (!$donasi) {
            Response::error('Program galang dana tidak ditemukan.', 404);
        }

        $tipe    = trim((string) ($body['tipe'] ?? 'pemasukan'));
        $nominal = (float) ($body['nominal'] ?? 0);
        $tanggal = trim((string) ($body['tanggal'] ?? date('Y-m-d')));
        $metode  = trim((string) ($body['metode_pembayaran'] ?? 'tunai'));
        $namaPihak = trim((string) ($body['donatur_atau_penerima'] ?? ''));
        $keterangan = trim((string) ($body['keterangan'] ?? ''));
        $posId   = !empty($donasi['pos_id']) ? (int) $donasi['pos_id'] : 3;

        if (!in_array($tipe, ['pemasukan', 'pengeluaran'], true) || $nominal <= 0) {
            Response::error('Nominal harus lebih dari Rp 0.', 422);
        }

        $terkumpul = (float) $donasi['donasi_masuk_aktual'];
        $tersalurkan = (float) $donasi['donasi_keluar_aktual'];
        $sisaDanaDonasi = max(0.0, $terkumpul - $tersalurkan);

        if ($tipe === 'pengeluaran') {
            if ($sisaDanaDonasi <= 0) {
                Response::error('Belum ada dana donasi yang terkumpul untuk disalurkan (Siap salur: Rp 0). Silakan catat donasi masuk terlebih dahulu.', 422);
            }
            if ($nominal > $sisaDanaDonasi) {
                $sisaFmt = 'Rp ' . number_format($sisaDanaDonasi, 0, ',', '.');
                Response::error("Nominal penyaluran tidak boleh melebihi sisa dana terkumpul yang siap disalurkan ($sisaFmt).", 422);
            }

            // Cek juga saldo kas penampung agar tidak minus
            $stmtSaldoKas = $pdo->prepare('
                SELECT
                    COALESCE(SUM(CASE WHEN tipe = "pemasukan" THEN nominal ELSE 0 END), 0) -
                    COALESCE(SUM(CASE WHEN tipe = "pengeluaran" THEN nominal ELSE 0 END), 0)
                FROM keuangan_transaksi
                WHERE pos_id = :pid
            ');
            $stmtSaldoKas->execute(['pid' => $posId]);
            $saldoKas = (float) $stmtSaldoKas->fetchColumn();
            if ($saldoKas <= 0) {
                Response::error('Kas penampung donasi belum memiliki saldo dana masuk (Rp 0).', 422);
            }
            if ($nominal > $saldoKas) {
                $kasFmt = 'Rp ' . number_format(max(0, $saldoKas), 0, ',', '.');
                Response::error("Nominal penyaluran melebihi saldo kas saat ini ($kasFmt).", 422);
            }
        }

        // Pastikan kategori keuangan tersedia
        $namaKat = $tipe === 'pemasukan' ? 'Donasi Sosial & Kemanusiaan' : 'Penyaluran Donasi & Bantuan Sosial';
        $katStmt = $pdo->prepare('SELECT id FROM keuangan_kategori WHERE LOWER(nama_kategori) = LOWER(:n) AND tipe = :t LIMIT 1');
        $katStmt->execute(['n' => $namaKat, 't' => $tipe]);
        $katRow = $katStmt->fetch();

        if ($katRow) {
            $kategoriId = (int) $katRow['id'];
        } else {
            $ketKat = $tipe === 'pemasukan'
                ? 'Penerimaan donasi galang dana sosial dan kemanusiaan jamaah'
                : 'Penyaluran bantuan dari program galang dana sosial masjid';
            $insKat = $pdo->prepare('INSERT INTO keuangan_kategori (nama_kategori, tipe, keterangan) VALUES (:n, :t, :k)');
            $insKat->execute(['n' => $namaKat, 't' => $tipe, 'k' => $ketKat]);
            $kategoriId = (int) $pdo->lastInsertId();
        }

        if ($namaPihak === '') {
            $namaPihak = $tipe === 'pemasukan' ? 'Hamba Allah' : (string) $donasi['penerima_manfaat'];
        }

        $judulTransaksi = ($tipe === 'pemasukan' ? 'Donasi Masuk: ' : 'Penyaluran Donasi: ') . $donasi['judul'];
        if ($keterangan === '') {
            $keterangan = $tipe === 'pemasukan'
                ? 'Donasi dari ' . $namaPihak . ' untuk ' . $donasi['judul']
                : 'Penyaluran dana bantuan kepada ' . $namaPihak . ' (' . $donasi['judul'] . ')';
        }

        $ins = $pdo->prepare('
            INSERT INTO keuangan_transaksi
                (pos_id, kategori_id, donasi_id, tipe, judul, nominal, tanggal, metode_pembayaran, donatur_atau_penerima, keterangan, created_by)
            VALUES
                (:pos_id, :kategori_id, :donasi_id, :tipe, :judul, :nominal, :tanggal, :metode, :pihak, :keterangan, :created_by)
        ');
        $ins->execute([
            'pos_id'      => $posId,
            'kategori_id' => $kategoriId,
            'donasi_id'   => $id,
            'tipe'        => $tipe,
            'judul'       => $judulTransaksi,
            'nominal'     => $nominal,
            'tanggal'     => $tanggal,
            'metode'      => in_array($metode, ['tunai', 'transfer', 'qris'], true) ? $metode : 'tunai',
            'pihak'       => $namaPihak,
            'keterangan'  => $keterangan,
            'created_by'  => isset($user['id']) ? (int) $user['id'] : null,
        ]);

        self::syncSaldoDonasi($pdo, $id);

        $updated = $pdo->query("
            SELECT d.*, p.nama_pos, p.kode_pos,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE donasi_id = d.id AND tipe = 'pemasukan'), 0) AS donasi_masuk_aktual,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE donasi_id = d.id AND tipe = 'pengeluaran'), 0) AS donasi_keluar_aktual,
                   COALESCE((SELECT COUNT(*) FROM keuangan_transaksi WHERE donasi_id = d.id AND tipe = 'pemasukan'), 0) AS jumlah_donatur
            FROM donasi d
            LEFT JOIN keuangan_pos p ON d.pos_id = p.id
            WHERE d.id = $id
        ")->fetch();

        $msg = $tipe === 'pemasukan'
            ? 'Donasi berhasil dicatat dan saldo kas otomatis bertambah.'
            : 'Penyaluran dana berhasil dicatat dan saldo kas otomatis terpotong.';

        Response::json(self::enrichRow($updated), $msg, 201);
    }
}

