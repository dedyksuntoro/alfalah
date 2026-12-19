<?php
declare(strict_types=1);

class AcaraController
{
    /**
     * Sinkronisasi otomatis anggaran acara dengan transaksi pengeluaran di Modul Keuangan.
     * - Jika anggaran > 0: buat atau perbarui transaksi pengeluaran pada Kas (pos_id) yang dipilih.
     * - Jika anggaran <= 0: hapus transaksi pengeluaran acara terkait jika sebelumnya pernah dibuat.
     */
    private static function syncAnggaranKeuangan(PDO $pdo, array $acara, ?int $userId = null): void
    {
        $acaraId = (int) $acara['id'];
        $anggaran = (float) ($acara['anggaran'] ?? 0);

        if ($anggaran <= 0) {
            $del = $pdo->prepare('DELETE FROM keuangan_transaksi WHERE acara_id = :aid');
            $del->execute(['aid' => $acaraId]);
            return;
        }

        $posId = !empty($acara['pos_id']) ? (int) $acara['pos_id'] : 1;
        $namaAcara = trim((string) ($acara['nama_acara'] ?? 'Kegiatan Masjid'));
        $tanggal = (string) ($acara['tanggal_mulai'] ?? date('Y-m-d'));
        $pj = !empty($acara['penanggung_jawab']) ? trim((string) $acara['penanggung_jawab']) : 'Panitia Acara';

        // Pastikan kategori pengeluaran untuk acara tersedia
        $katStmt = $pdo->prepare("SELECT id FROM keuangan_kategori WHERE LOWER(nama_kategori) = LOWER(:nama) AND tipe = 'pengeluaran' LIMIT 1");
        $katStmt->execute(['nama' => 'Kegiatan & Acara Masjid']);
        $katRow = $katStmt->fetch();

        if ($katRow) {
            $kategoriId = (int) $katRow['id'];
        } else {
            $insKat = $pdo->prepare("INSERT INTO keuangan_kategori (nama_kategori, tipe, keterangan) VALUES ('Kegiatan & Acara Masjid', 'pengeluaran', 'Pengeluaran anggaran agenda dan kegiatan acara masjid')");
            $insKat->execute();
            $kategoriId = (int) $pdo->lastInsertId();
        }

        $judulTransaksi = 'Anggaran Acara: ' . $namaAcara;
        $ketTransaksi = 'Alokasi anggaran kegiatan ' . $namaAcara . (!empty($acara['deskripsi']) ? ' (' . $acara['deskripsi'] . ')' : '');

        // Cek apakah sudah ada transaksi untuk acara_id ini
        $cek = $pdo->prepare('SELECT id FROM keuangan_transaksi WHERE acara_id = :aid LIMIT 1');
        $cek->execute(['aid' => $acaraId]);
        $existing = $cek->fetch();

        if ($existing) {
            $upd = $pdo->prepare("
                UPDATE keuangan_transaksi
                SET pos_id = :pos_id,
                    kategori_id = :kategori_id,
                    tipe = 'pengeluaran',
                    judul = :judul,
                    nominal = :nominal,
                    tanggal = :tanggal,
                    donatur_atau_penerima = :penerima,
                    keterangan = :keterangan
                WHERE id = :id
            ");
            $upd->execute([
                'pos_id'      => $posId,
                'kategori_id' => $kategoriId,
                'judul'       => $judulTransaksi,
                'nominal'     => $anggaran,
                'tanggal'     => $tanggal,
                'penerima'    => $pj,
                'keterangan'  => $ketTransaksi,
                'id'          => (int) $existing['id'],
            ]);
        } else {
            $ins = $pdo->prepare("
                INSERT INTO keuangan_transaksi
                    (pos_id, kategori_id, acara_id, tipe, judul, nominal, tanggal, metode_pembayaran, donatur_atau_penerima, keterangan, created_by)
                VALUES
                    (:pos_id, :kategori_id, :acara_id, 'pengeluaran', :judul, :nominal, :tanggal, 'tunai', :penerima, :keterangan, :created_by)
            ");
            $ins->execute([
                'pos_id'      => $posId,
                'kategori_id' => $kategoriId,
                'acara_id'    => $acaraId,
                'judul'       => $judulTransaksi,
                'nominal'     => $anggaran,
                'tanggal'     => $tanggal,
                'penerima'    => $pj,
                'keterangan'  => $ketTransaksi,
                'created_by'  => $userId,
            ]);
        }
    }

    public static function index(): void
    {
        $user = JwtHelper::requirePermission('acara', 'read');
        $pdo = Database::getConnection();
        $rows = $pdo->query('
            SELECT a.*, p.nama_pos, p.kode_pos
            FROM acara a
            LEFT JOIN keuangan_pos p ON a.pos_id = p.id
            ORDER BY a.tanggal_mulai ASC, a.id DESC
        ')->fetchAll();

        // Pastikan acara yang memiliki anggaran > 0 namun belum tercatat di keuangan_transaksi ikut tersinkron
        $uid = isset($user['id']) ? (int) $user['id'] : null;
        foreach ($rows as $r) {
            if ((float) ($r['anggaran'] ?? 0) > 0) {
                $cek = $pdo->prepare('SELECT id FROM keuangan_transaksi WHERE acara_id = :aid LIMIT 1');
                $cek->execute(['aid' => (int) $r['id']]);
                if (!$cek->fetch()) {
                    self::syncAnggaranKeuangan($pdo, $r, $uid);
                }
            }
        }

        Response::json(ImageHelper::sanitizeRows($rows));
    }

    /**
     * Hitung saldo tersedia pada suatu Kas (pos_id).
     * Jika $excludeAcaraId diberikan (saat edit acara), kecualikan transaksi pengeluaran acara tersebut
     * agar anggaran lama tidak terhitung mengurangi saldo tersedia dua kali.
     */
    private static function getAvailableSaldoPos(PDO $pdo, int $posId, ?int $excludeAcaraId = null): array
    {
        $posStmt = $pdo->prepare('SELECT nama_pos FROM keuangan_pos WHERE id = :id LIMIT 1');
        $posStmt->execute(['id' => $posId]);
        $namaPos = (string) ($posStmt->fetchColumn() ?: 'Kas #' . $posId);

        $sql = '
            SELECT
                COALESCE(SUM(CASE WHEN tipe = "pemasukan" THEN nominal ELSE 0 END), 0) -
                COALESCE(SUM(CASE WHEN tipe = "pengeluaran" THEN nominal ELSE 0 END), 0) AS saldo
            FROM keuangan_transaksi
            WHERE pos_id = :pos_id
        ';
        $params = ['pos_id' => $posId];

        if ($excludeAcaraId !== null) {
            $sql .= ' AND (acara_id IS NULL OR acara_id != :exclude_aid)';
            $params['exclude_aid'] = $excludeAcaraId;
        }

        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $saldo = (float) $stmt->fetchColumn();

        return [
            'nama_pos' => $namaPos,
            'saldo'    => $saldo,
        ];
    }

    public static function store(): void
    {
        $user = JwtHelper::requirePermission('acara', 'create');
        $body = Response::getJsonBody();

        $nama         = trim((string) ($body['nama_acara'] ?? ''));
        $kategori     = trim((string) ($body['kategori'] ?? ''));
        $tanggalMulai = trim((string) ($body['tanggal_mulai'] ?? ''));
        $waktu        = trim((string) ($body['waktu'] ?? ''));
        $lokasi       = trim((string) ($body['lokasi'] ?? ''));

        if ($nama === '' || $kategori === '' || $tanggalMulai === '' || $waktu === '' || $lokasi === '') {
            Response::error('Nama acara, kategori, tanggal mulai, waktu pelaksanaan, dan lokasi acara wajib diisi.', 422);
        }

        $anggaran = (float) ($body['anggaran'] ?? 0);
        $posId = !empty($body['pos_id']) ? (int) $body['pos_id'] : null;

        if ($anggaran > 0 && $posId === null) {
            Response::error('Sumber kas anggaran wajib dipilih jika anggaran lebih dari Rp 0.', 422);
        }

        $pdo = Database::getConnection();

        if ($anggaran > 0 && $posId !== null) {
            $posInfo = self::getAvailableSaldoPos($pdo, $posId, null);
            if ($anggaran > $posInfo['saldo']) {
                $saldoFmt = 'Rp ' . number_format(max(0, $posInfo['saldo']), 0, ',', '.');
                Response::error(
                    'Anggaran tidak boleh melebihi saldo ' . $posInfo['nama_pos'] . ' (Saldo tersedia: ' . $saldoFmt . ').',
                    422
                );
            }
        }

        $stmt = $pdo->prepare('
            INSERT INTO acara
                (nama_acara, kategori, tanggal_mulai, tanggal_selesai, waktu, lokasi, penanggung_jawab, anggaran, pos_id, deskripsi, poster_url, tampil_di_tv, status)
            VALUES
                (:nama_acara, :kategori, :tanggal_mulai, :tanggal_selesai, :waktu, :lokasi, :penanggung_jawab, :anggaran, :pos_id, :deskripsi, :poster_url, :tampil_di_tv, :status)
        ');
        $stmt->execute([
            'nama_acara'       => $nama,
            'kategori'         => $kategori,
            'tanggal_mulai'    => $tanggalMulai,
            'tanggal_selesai'  => $body['tanggal_selesai'] ?? $tanggalMulai,
            'waktu'            => $waktu,
            'lokasi'           => $lokasi,
            'penanggung_jawab' => $body['penanggung_jawab'] ?? null,
            'anggaran'         => $anggaran,
            'pos_id'           => $posId,
            'deskripsi'        => $body['deskripsi'] ?? null,
            'poster_url'       => $body['poster_url'] ?? null,
            'tampil_di_tv'     => isset($body['tampil_di_tv']) ? (int) $body['tampil_di_tv'] : 1,
            'status'           => $body['status'] ?? 'akan_datang',
        ]);

        $id = (int) $pdo->lastInsertId();
        ImageHelper::handleUpload($pdo, 'acara', $id, $body);
        $row = $pdo->query("
            SELECT a.*, p.nama_pos, p.kode_pos
            FROM acara a
            LEFT JOIN keuangan_pos p ON a.pos_id = p.id
            WHERE a.id = $id
        ")->fetch();

        if ($row) {
            self::syncAnggaranKeuangan($pdo, $row, isset($user['id']) ? (int) $user['id'] : null);
        }

        Response::json(ImageHelper::sanitizeRows([$row])[0], 'Acara berhasil ditambahkan dan anggaran disinkronkan ke kas keuangan.', 201);
    }

    public static function update(int $id): void
    {
        $user = JwtHelper::requirePermission('acara', 'update');
        $body = Response::getJsonBody();
        $pdo = Database::getConnection();

        $oldStmt = $pdo->prepare('SELECT * FROM acara WHERE id = :id LIMIT 1');
        $oldStmt->execute(['id' => $id]);
        $oldAcara = $oldStmt->fetch();
        if (!$oldAcara) {
            Response::error('Acara tidak ditemukan.', 404);
        }

        $targetAnggaran = array_key_exists('anggaran', $body) ? (float) $body['anggaran'] : (float) ($oldAcara['anggaran'] ?? 0);
        $targetPosId = array_key_exists('pos_id', $body) && !empty($body['pos_id'])
            ? (int) $body['pos_id']
            : (!empty($oldAcara['pos_id']) ? (int) $oldAcara['pos_id'] : 1);

        if ($targetAnggaran > 0) {
            $posInfo = self::getAvailableSaldoPos($pdo, $targetPosId, $id);
            if ($targetAnggaran > $posInfo['saldo']) {
                $saldoFmt = 'Rp ' . number_format(max(0, $posInfo['saldo']), 0, ',', '.');
                Response::error(
                    'Anggaran tidak boleh melebihi saldo ' . $posInfo['nama_pos'] . ' (Saldo tersedia: ' . $saldoFmt . ').',
                    422
                );
            }
        }

        $fields = [
            'nama_acara', 'kategori', 'tanggal_mulai', 'tanggal_selesai',
            'waktu', 'lokasi', 'penanggung_jawab', 'anggaran', 'pos_id',
            'deskripsi', 'poster_url', 'tampil_di_tv', 'status'
        ];
        $sets = [];
        $params = ['id' => $id];
        foreach ($fields as $f) {
            if (array_key_exists($f, $body)) {
                $sets[] = "`$f` = :$f";
                $params[$f] = $body[$f];
            }
        }

        if (!empty($sets)) {
            $stmt = $pdo->prepare('UPDATE acara SET ' . implode(', ', $sets) . ' WHERE id = :id');
            $stmt->execute($params);
        }

        ImageHelper::handleUpload($pdo, 'acara', $id, $body);
        $row = $pdo->query("
            SELECT a.*, p.nama_pos, p.kode_pos
            FROM acara a
            LEFT JOIN keuangan_pos p ON a.pos_id = p.id
            WHERE a.id = $id
        ")->fetch();

        if ($row) {
            self::syncAnggaranKeuangan($pdo, $row, isset($user['id']) ? (int) $user['id'] : null);
        }

        Response::json(ImageHelper::sanitizeRows([$row])[0], 'Acara berhasil diperbarui dan anggaran disinkronkan ke kas keuangan.');
    }

    public static function destroy(int $id): void
    {
        JwtHelper::requirePermission('acara', 'delete');
        $pdo = Database::getConnection();

        // Hapus otomatis transaksi pengeluaran anggaran acara terkait di keuangan
        $delTrans = $pdo->prepare('DELETE FROM keuangan_transaksi WHERE acara_id = :id');
        $delTrans->execute(['id' => $id]);

        $stmt = $pdo->prepare('DELETE FROM acara WHERE id = :id');
        $stmt->execute(['id' => $id]);
        Response::json(['id' => $id], 'Acara beserta catatan anggarannya di keuangan berhasil dihapus.');
    }
}

