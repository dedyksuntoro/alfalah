<?php
declare(strict_types=1);

class KajianController
{
    public static function index(): void
    {
        JwtHelper::requirePermission('kajian', 'read');
        $pdo = Database::getConnection();
        $status = $_GET['status'] ?? null;

        if ($status) {
            $stmt = $pdo->prepare('SELECT * FROM kajian WHERE status = :status ORDER BY tanggal ASC, id DESC');
            $stmt->execute(['status' => $status]);
            $rows = $stmt->fetchAll();
        } else {
            $rows = $pdo->query('SELECT * FROM kajian ORDER BY tanggal ASC, id DESC')->fetchAll();
        }

        Response::json(ImageHelper::sanitizeRows($rows));
    }

    public static function store(): void
    {
        JwtHelper::requirePermission('kajian', 'create');
        $body = Response::getJsonBody();

        $judul        = trim((string) ($body['judul'] ?? ''));
        $pemateri     = trim((string) ($body['pemateri'] ?? ''));
        $kitabTema    = trim((string) ($body['kitab_atau_tema'] ?? ''));
        $tipe         = trim((string) ($body['tipe'] ?? ''));
        $tanggal      = trim((string) ($body['tanggal'] ?? ''));
        $waktuMulai   = trim((string) ($body['waktu_mulai'] ?? ''));
        $waktuSelesai = trim((string) ($body['waktu_selesai'] ?? ''));
        $lokasi       = trim((string) ($body['lokasi'] ?? ''));

        if (
            $judul === '' ||
            $pemateri === '' ||
            $kitabTema === '' ||
            $tipe === '' ||
            $tanggal === '' ||
            $waktuMulai === '' ||
            $waktuSelesai === '' ||
            $lokasi === ''
        ) {
            Response::error('Judul, pemateri, tema, jenis kajian, tanggal, waktu mulai & selesai, serta lokasi wajib diisi.', 422);
        }

        $pdo = Database::getConnection();
        $stmt = $pdo->prepare('
            INSERT INTO kajian
                (judul, pemateri, kitab_atau_tema, tipe, hari_rutin, tanggal, waktu_mulai, waktu_selesai, lokasi, deskripsi, poster_url, tampil_di_tv, status)
            VALUES
                (:judul, :pemateri, :kitab_atau_tema, :tipe, :hari_rutin, :tanggal, :waktu_mulai, :waktu_selesai, :lokasi, :deskripsi, :poster_url, :tampil_di_tv, :status)
        ');
        $stmt->execute([
            'judul'           => $judul,
            'pemateri'        => $pemateri,
            'kitab_atau_tema' => $kitabTema,
            'tipe'            => $tipe,
            'hari_rutin'      => $body['hari_rutin'] ?? null,
            'tanggal'         => $tanggal,
            'waktu_mulai'     => $waktuMulai,
            'waktu_selesai'   => $waktuSelesai,
            'lokasi'          => $lokasi,
            'deskripsi'       => $body['deskripsi'] ?? null,
            'poster_url'      => $body['poster_url'] ?? null,
            'tampil_di_tv'    => isset($body['tampil_di_tv']) ? (int) $body['tampil_di_tv'] : 1,
            'status'          => $body['status'] ?? 'aktif',
        ]);

        $id = (int) $pdo->lastInsertId();
        ImageHelper::handleUpload($pdo, 'kajian', $id, $body);
        $row = $pdo->query("SELECT * FROM kajian WHERE id = $id")->fetch();
        Response::json(ImageHelper::sanitizeRows([$row])[0], 'Jadwal kajian berhasil ditambahkan.', 201);
    }

    public static function update(int $id): void
    {
        JwtHelper::requirePermission('kajian', 'update');
        $body = Response::getJsonBody();
        $pdo = Database::getConnection();

        $fields = [
            'judul', 'pemateri', 'kitab_atau_tema', 'tipe', 'hari_rutin',
            'tanggal', 'waktu_mulai', 'waktu_selesai', 'lokasi',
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
            $stmt = $pdo->prepare('UPDATE kajian SET ' . implode(', ', $sets) . ' WHERE id = :id');
            $stmt->execute($params);
        }

        ImageHelper::handleUpload($pdo, 'kajian', $id, $body);
        $row = $pdo->query("SELECT * FROM kajian WHERE id = $id")->fetch();
        Response::json(ImageHelper::sanitizeRows([$row])[0], 'Jadwal kajian berhasil diperbarui.');
    }

    public static function destroy(int $id): void
    {
        JwtHelper::requirePermission('kajian', 'delete');
        $pdo = Database::getConnection();
        $stmt = $pdo->prepare('DELETE FROM kajian WHERE id = :id');
        $stmt->execute(['id' => $id]);
        Response::json(['id' => $id], 'Jadwal kajian berhasil dihapus.');
    }

    public static function getJenis(): void
    {
        JwtHelper::requirePermission('kajian', 'read');
        $pdo = Database::getConnection();
        $rows = $pdo->query('SELECT * FROM kajian_jenis ORDER BY id ASC')->fetchAll();

        // Fallback default jika tabel belum diisi
        if (empty($rows)) {
            $rows = [
                ['id' => 1, 'nama_jenis' => 'Kajian Rutin', 'deskripsi' => 'Kajian berkala/harian/mingguan untuk jamaah masjid'],
                ['id' => 2, 'nama_jenis' => 'Tematik', 'deskripsi' => 'Kajian dengan topik khusus atau pembahasan tertentu'],
                ['id' => 3, 'nama_jenis' => 'Tabligh Akbar', 'deskripsi' => 'Kajian akbar berskala luas, umum, dan undangan massal'],
            ];
        }

        Response::json(ImageHelper::sanitizeRows($rows));
    }

    public static function storeJenis(): void
    {
        JwtHelper::requirePermission('kajian', 'create');
        $body = Response::getJsonBody();
        $nama = trim((string) ($body['nama_jenis'] ?? ''));
        $deskripsi = trim((string) ($body['deskripsi'] ?? ''));

        if ($nama === '') {
            Response::error('Nama jenis kajian wajib diisi.', 422);
        }

        $pdo = Database::getConnection();

        // Cek duplikasi
        $check = $pdo->prepare('SELECT * FROM kajian_jenis WHERE LOWER(nama_jenis) = LOWER(:nama) LIMIT 1');
        $check->execute(['nama' => $nama]);
        $existing = $check->fetch();
        if ($existing) {
            Response::json($existing, 'Jenis kajian sudah ada.');
            return;
        }

        $stmt = $pdo->prepare('INSERT INTO kajian_jenis (nama_jenis, deskripsi) VALUES (:nama, :deskripsi)');
        $stmt->execute([
            'nama'      => $nama,
            'deskripsi' => $deskripsi !== '' ? $deskripsi : null,
        ]);

        $id = (int) $pdo->lastInsertId();
        $row = $pdo->query("SELECT * FROM kajian_jenis WHERE id = $id")->fetch();
        Response::json($row, 'Jenis kajian berhasil ditambahkan.', 201);
    }
}

