<?php
declare(strict_types=1);

class ProyekController
{
    /**
     * Hitung persentase pengerjaan proyek murni berpatokan pada rentang tanggal,
     * terlepas dari apapun status proyeknya (status manual).
     */
    public static function hitungProgresPengerjaan(array $row): int
    {
        $tglMulaiStr = !empty($row['tanggal_mulai']) ? $row['tanggal_mulai'] : (!empty($row['created_at']) ? substr((string) $row['created_at'], 0, 10) : date('Y-m-d'));
        $tglSelesaiStr = !empty($row['target_selesai']) ? $row['target_selesai'] : null;

        if (!$tglSelesaiStr) {
            return 0;
        }

        try {
            $tglMulai = new DateTime((string) $tglMulaiStr);
            $tglSelesai = new DateTime((string) $tglSelesaiStr);
            $now = new DateTime(date('Y-m-d'));

            if ($now < $tglMulai) {
                return 0;
            }
            if ($now >= $tglSelesai) {
                return 100;
            }

            $totalHari = max(1, (int) $tglMulai->diff($tglSelesai)->days);
            $hariLewat = (int) $tglMulai->diff($now)->days;

            return (int) min(100, max(0, round(($hariLewat / $totalHari) * 100)));
        } catch (Throwable $e) {
            return 0;
        }
    }

    /**
     * Sinkronisasi ulang nilai dana_terkumpul pada tabel proyek berdasarkan mutasi pemasukan di keuangan_transaksi.
     */
    public static function syncSaldoProyek(PDO $pdo, int $proyekId): void
    {
        $stmt = $pdo->prepare('
            SELECT COALESCE(SUM(nominal), 0)
            FROM keuangan_transaksi
            WHERE proyek_id = :pid AND tipe = "pemasukan"
        ');
        $stmt->execute(['pid' => $proyekId]);
        $terkumpul = (float) $stmt->fetchColumn();

        $upd = $pdo->prepare('UPDATE proyek SET dana_terkumpul = :terkumpul WHERE id = :id');
        $upd->execute([
            'terkumpul' => $terkumpul,
            'id'        => $proyekId,
        ]);
    }

    private static function enrichRow(array $row): array
    {
        $target = (float) ($row['target_dana'] ?? 0);
        // Gunakan hasil SUM transaksi jika ada, atau nilai dana_terkumpul bawaan jika lebih besar (untuk data seed awal)
        $masukTransaksi = (float) ($row['donasi_masuk_transaksi'] ?? 0);
        $terkumpul = max((float) ($row['dana_terkumpul'] ?? 0), $masukTransaksi);
        $realisasi = (float) ($row['realisasi_biaya_proyek'] ?? 0);

        $row['target_dana']            = $target;
        $row['dana_terkumpul']         = $terkumpul;
        $row['realisasi_biaya_proyek'] = $realisasi;
        $row['persentase_dana']        = $target > 0 ? round(min(100, ($terkumpul / $target) * 100), 1) : 0.0;
        $row['kekurangan_dana']        = max(0.0, $target - $terkumpul);
        $row['sisa_dana_proyek']       = max(0.0, $terkumpul - $realisasi);
        $row['jumlah_wakif']           = (int) ($row['jumlah_wakif'] ?? 0);

        $pct = self::hitungProgresPengerjaan($row);
        $row['persentase_pengerjaan'] = $pct;
        $row['persentase_fisik']      = $pct;

        if (($row['status'] ?? '') === 'berjalan') {
            $row['status'] = 'pengerjaan';
        }

        return $row;
    }

    public static function index(): void
    {
        JwtHelper::requirePermission('proyek', 'read');
        $pdo = Database::getConnection();
        $rows = $pdo->query('
            SELECT p.*,
                   kp.nama_pos, kp.kode_pos,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE proyek_id = p.id AND tipe = "pemasukan"), 0) AS donasi_masuk_transaksi,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE proyek_id = p.id AND tipe = "pengeluaran"), 0) AS realisasi_biaya_proyek,
                   COALESCE((SELECT COUNT(*) FROM keuangan_transaksi WHERE proyek_id = p.id AND tipe = "pemasukan"), 0) AS jumlah_wakif
            FROM proyek p
            LEFT JOIN keuangan_pos kp ON p.pos_id = kp.id
            ORDER BY p.id DESC
        ')->fetchAll();

        foreach ($rows as &$row) {
            $row = self::enrichRow($row);
        }

        Response::json(ImageHelper::sanitizeRows($rows));
    }

    public static function store(): void
    {
        JwtHelper::requirePermission('proyek', 'create');
        $body = Response::getJsonBody();

        $nama = trim((string) ($body['nama_proyek'] ?? ''));
        $targetDana = (float) ($body['target_dana'] ?? 0);
        $status = trim((string) ($body['status'] ?? ''));
        $tglMulai = trim((string) ($body['tanggal_mulai'] ?? ''));
        $posId = !empty($body['pos_id']) ? (int) $body['pos_id'] : null;

        if ($nama === '' || $targetDana <= 0 || $status === '' || $tglMulai === '' || $posId === null) {
            Response::error('Nama proyek, target dana (> 0), status proyek, tanggal mulai, dan kas penampung wajib diisi.', 422);
        }

        if ($status === 'berjalan') {
            $status = 'pengerjaan';
        }

        $targetSelesai = !empty($body['target_selesai']) ? trim((string) $body['target_selesai']) : null;

        $pctPengerjaan = self::hitungProgresPengerjaan([
            'tanggal_mulai'  => $tglMulai,
            'target_selesai' => $targetSelesai,
        ]);

        $pdo = Database::getConnection();
        $stmt = $pdo->prepare('
            INSERT INTO proyek
                (nama_proyek, deskripsi, target_dana, dana_terkumpul, pos_id, persentase_fisik, tanggal_mulai, target_selesai, penanggung_jawab, foto_url, tampil_di_tv, status)
            VALUES
                (:nama_proyek, :deskripsi, :target_dana, 0, :pos_id, :persentase_fisik, :tanggal_mulai, :target_selesai, :penanggung_jawab, :foto_url, :tampil_di_tv, :status)
        ');
        $stmt->execute([
            'nama_proyek'      => $nama,
            'deskripsi'        => !empty($body['deskripsi']) ? trim((string) $body['deskripsi']) : null,
            'target_dana'      => $targetDana,
            'pos_id'           => $posId,
            'persentase_fisik' => $pctPengerjaan,
            'tanggal_mulai'    => $tglMulai,
            'target_selesai'   => $targetSelesai,
            'penanggung_jawab' => !empty($body['penanggung_jawab']) ? trim((string) $body['penanggung_jawab']) : null,
            'foto_url'         => $body['foto_url'] ?? null,
            'tampil_di_tv'     => isset($body['tampil_di_tv']) ? (int) $body['tampil_di_tv'] : 1,
            'status'           => $status,
        ]);

        $id = (int) $pdo->lastInsertId();
        ImageHelper::handleUpload($pdo, 'proyek', $id, $body);
        $row = $pdo->query("
            SELECT p.*, kp.nama_pos, kp.kode_pos,
                   0 AS donasi_masuk_transaksi, 0 AS realisasi_biaya_proyek, 0 AS jumlah_wakif
            FROM proyek p
            LEFT JOIN keuangan_pos kp ON p.pos_id = kp.id
            WHERE p.id = $id
        ")->fetch();

        Response::json(ImageHelper::sanitizeRows([self::enrichRow($row)])[0], 'Proyek berhasil ditambahkan.', 201);
    }

    public static function update(int $id): void
    {
        JwtHelper::requirePermission('proyek', 'update');
        $body = Response::getJsonBody();
        $pdo = Database::getConnection();

        $existing = $pdo->query("SELECT * FROM proyek WHERE id = $id")->fetch();
        if (!$existing) {
            Response::error('Proyek tidak ditemukan.', 404);
        }

        $calcRow = array_merge($existing, $body);
        $newPct = self::hitungProgresPengerjaan($calcRow);

        $fields = [
            'nama_proyek', 'deskripsi', 'target_dana', 'pos_id',
            'tanggal_mulai', 'target_selesai',
            'penanggung_jawab', 'foto_url', 'tampil_di_tv', 'status'
        ];
        $sets = [
            '`persentase_fisik` = :persentase_fisik',
        ];
        $params = [
            'id'               => $id,
            'persentase_fisik' => $newPct,
        ];

        foreach ($fields as $f) {
            if (array_key_exists($f, $body)) {
                $val = $body[$f];
                if ($f === 'status') {
                    $val = trim((string) $val);
                    if ($val === '') {
                        Response::error('Status proyek wajib dipilih.', 422);
                    }
                    if ($val === 'berjalan') {
                        $val = 'pengerjaan';
                    }
                } elseif ($f === 'target_selesai' && ($val === '' || $val === null)) {
                    $val = null;
                }
                $sets[] = "`$f` = :$f";
                $params[$f] = $val;
            }
        }

        if (!empty($sets)) {
            $stmt = $pdo->prepare('UPDATE proyek SET ' . implode(', ', $sets) . ' WHERE id = :id');
            $stmt->execute($params);
        }

        // Jika pos_id diubah, sinkronkan pos_id pada transaksi keuangan proyek terkait
        if (array_key_exists('pos_id', $body) && !empty($body['pos_id'])) {
            $pdo->prepare('UPDATE keuangan_transaksi SET pos_id = :pid WHERE proyek_id = :prid')
                ->execute(['pid' => (int) $body['pos_id'], 'prid' => $id]);
        }

        ImageHelper::handleUpload($pdo, 'proyek', $id, $body);
        $row = $pdo->query("
            SELECT p.*, kp.nama_pos, kp.kode_pos,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE proyek_id = p.id AND tipe = 'pemasukan'), 0) AS donasi_masuk_transaksi,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE proyek_id = p.id AND tipe = 'pengeluaran'), 0) AS realisasi_biaya_proyek,
                   COALESCE((SELECT COUNT(*) FROM keuangan_transaksi WHERE proyek_id = p.id AND tipe = 'pemasukan'), 0) AS jumlah_wakif
            FROM proyek p
            LEFT JOIN keuangan_pos kp ON p.pos_id = kp.id
            WHERE p.id = $id
        ")->fetch();

        Response::json(ImageHelper::sanitizeRows([self::enrichRow($row)])[0], 'Data proyek berhasil diperbarui.');
    }

    public static function destroy(int $id): void
    {
        JwtHelper::requirePermission('proyek', 'delete');
        $pdo = Database::getConnection();

        // Hapus transaksi proyek terkait di keuangan
        $pdo->prepare('DELETE FROM keuangan_transaksi WHERE proyek_id = :id')->execute(['id' => $id]);

        $stmt = $pdo->prepare('DELETE FROM proyek WHERE id = :id');
        $stmt->execute(['id' => $id]);
        Response::json(['id' => $id], 'Proyek beserta catatan mutasinya berhasil dihapus.');
    }

    /**
     * Daftar riwayat dana masuk (wakaf/donasi proyek) dan pengeluaran biaya proyek.
     */
    public static function mutasi(int $id): void
    {
        JwtHelper::requirePermission('proyek', 'read');
        $pdo = Database::getConnection();

        $stmt = $pdo->prepare('
            SELECT t.*, k.nama_kategori, p.nama_pos, p.kode_pos
            FROM keuangan_transaksi t
            LEFT JOIN keuangan_kategori k ON t.kategori_id = k.id
            LEFT JOIN keuangan_pos p ON t.pos_id = p.id
            WHERE t.proyek_id = :id
            ORDER BY t.tanggal DESC, t.id DESC
        ');
        $stmt->execute(['id' => $id]);
        Response::json($stmt->fetchAll());
    }

    /**
     * Catat Wakaf/Dana Masuk (pemasukan) atau Penggunaan Biaya Proyek (pengeluaran) langsung dari modul Proyek
     * dan otomatis tersinkron ke Kas pada Modul Keuangan.
     */
    public static function catatTransaksi(int $id): void
    {
        $user = JwtHelper::requirePermission('proyek', 'update');
        $body = Response::getJsonBody();
        $pdo = Database::getConnection();

        $stmtP = $pdo->prepare('
            SELECT p.*,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE proyek_id = p.id AND tipe = "pemasukan"), 0) AS donasi_masuk_transaksi,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE proyek_id = p.id AND tipe = "pengeluaran"), 0) AS realisasi_biaya_proyek
            FROM proyek p
            WHERE p.id = :id LIMIT 1
        ');
        $stmtP->execute(['id' => $id]);
        $proyek = $stmtP->fetch();
        if (!$proyek) {
            Response::error('Proyek tidak ditemukan.', 404);
        }

        $tipe       = trim((string) ($body['tipe'] ?? 'pemasukan'));
        $nominal    = (float) ($body['nominal'] ?? 0);
        $tanggal    = trim((string) ($body['tanggal'] ?? date('Y-m-d')));
        $metode     = trim((string) ($body['metode_pembayaran'] ?? 'tunai'));
        $namaPihak  = trim((string) ($body['donatur_atau_penerima'] ?? ''));
        $keterangan = trim((string) ($body['keterangan'] ?? ''));
        $posId      = !empty($proyek['pos_id']) ? (int) $proyek['pos_id'] : 2;

        if (!in_array($tipe, ['pemasukan', 'pengeluaran'], true) || $nominal <= 0) {
            Response::error('Nominal harus lebih dari Rp 0.', 422);
        }

        $terkumpul = max((float) $proyek['dana_terkumpul'], (float) $proyek['donasi_masuk_transaksi']);
        $realisasi = (float) $proyek['realisasi_biaya_proyek'];
        $sisaDanaProyek = max(0.0, $terkumpul - $realisasi);

        if ($tipe === 'pengeluaran') {
            if ($sisaDanaProyek <= 0) {
                Response::error('Belum ada dana proyek yang masuk (Sisa dana proyek: Rp 0). Silakan catat penerimaan wakaf/dana terlebih dahulu.', 422);
            }
            if ($nominal > $sisaDanaProyek) {
                $sisaFmt = 'Rp ' . number_format($sisaDanaProyek, 0, ',', '.');
                Response::error("Nominal biaya tidak boleh melebihi sisa dana proyek yang tersedia ($sisaFmt).", 422);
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
                Response::error('Kas penampung proyek belum memiliki saldo dana masuk (Rp 0).', 422);
            }
            if ($nominal > $saldoKas) {
                $kasFmt = 'Rp ' . number_format(max(0, $saldoKas), 0, ',', '.');
                Response::error("Nominal biaya melebihi saldo kas saat ini ($kasFmt).", 422);
            }
        }

        // Pastikan kategori keuangan tersedia
        $namaKat = $tipe === 'pemasukan' ? 'Wakaf & Donasi Pembangunan' : 'Biaya Pembangunan & Renovasi';
        $katStmt = $pdo->prepare('SELECT id FROM keuangan_kategori WHERE LOWER(nama_kategori) = LOWER(:n) AND tipe = :t LIMIT 1');
        $katStmt->execute(['n' => $namaKat, 't' => $tipe]);
        $katRow = $katStmt->fetch();

        if ($katRow) {
            $kategoriId = (int) $katRow['id'];
        } else {
            $ketKat = $tipe === 'pemasukan'
                ? 'Penerimaan wakaf dan infaq pembangunan/renovasi masjid'
                : 'Pengeluaran pembelian material, upah tukang, dan biaya proyek masjid';
            $insKat = $pdo->prepare('INSERT INTO keuangan_kategori (nama_kategori, tipe, keterangan) VALUES (:n, :t, :k)');
            $insKat->execute(['n' => $namaKat, 't' => $tipe, 'k' => $ketKat]);
            $kategoriId = (int) $pdo->lastInsertId();
        }

        if ($namaPihak === '') {
            $namaPihak = $tipe === 'pemasukan' ? 'Hamba Allah (Wakif)' : (string) ($proyek['penanggung_jawab'] ?: 'Panitia Pembangunan');
        }

        $judulTransaksi = ($tipe === 'pemasukan' ? 'Dana Proyek: ' : 'Biaya Proyek: ') . $proyek['nama_proyek'];
        if ($keterangan === '') {
            $keterangan = $tipe === 'pemasukan'
                ? 'Wakaf/donasi dari ' . $namaPihak . ' untuk proyek ' . $proyek['nama_proyek']
                : 'Pengeluaran biaya proyek ' . $proyek['nama_proyek'] . ' (' . $namaPihak . ')';
        }

        $ins = $pdo->prepare('
            INSERT INTO keuangan_transaksi
                (pos_id, kategori_id, proyek_id, tipe, judul, nominal, tanggal, metode_pembayaran, donatur_atau_penerima, keterangan, created_by)
            VALUES
                (:pos_id, :kategori_id, :proyek_id, :tipe, :judul, :nominal, :tanggal, :metode, :pihak, :keterangan, :created_by)
        ');
        $ins->execute([
            'pos_id'      => $posId,
            'kategori_id' => $kategoriId,
            'proyek_id'   => $id,
            'tipe'        => $tipe,
            'judul'       => $judulTransaksi,
            'nominal'     => $nominal,
            'tanggal'     => $tanggal,
            'metode'      => in_array($metode, ['tunai', 'transfer', 'qris'], true) ? $metode : 'tunai',
            'pihak'       => $namaPihak,
            'keterangan'  => $keterangan,
            'created_by'  => isset($user['id']) ? (int) $user['id'] : null,
        ]);

        if ($tipe === 'pemasukan') {
            $pdo->prepare('UPDATE proyek SET dana_terkumpul = dana_terkumpul + :nom WHERE id = :id')
                ->execute(['nom' => $nominal, 'id' => $id]);
        }

        $updated = $pdo->query("
            SELECT p.*, kp.nama_pos, kp.kode_pos,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE proyek_id = p.id AND tipe = 'pemasukan'), 0) AS donasi_masuk_transaksi,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE proyek_id = p.id AND tipe = 'pengeluaran'), 0) AS realisasi_biaya_proyek,
                   COALESCE((SELECT COUNT(*) FROM keuangan_transaksi WHERE proyek_id = p.id AND tipe = 'pemasukan'), 0) AS jumlah_wakif
            FROM proyek p
            LEFT JOIN keuangan_pos kp ON p.pos_id = kp.id
            WHERE p.id = $id
        ")->fetch();

        $msg = $tipe === 'pemasukan'
            ? 'Dana proyek berhasil dicatat dan saldo kas otomatis bertambah.'
            : 'Biaya proyek berhasil dicatat dan saldo kas otomatis terpotong.';

        Response::json(self::enrichRow($updated), $msg, 201);
    }
}
