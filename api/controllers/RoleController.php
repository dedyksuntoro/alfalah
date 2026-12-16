<?php
declare(strict_types=1);

require_once __DIR__ . '/../core/Response.php';
require_once __DIR__ . '/../core/Database.php';
require_once __DIR__ . '/../core/JwtHelper.php';

class RoleController
{
    public static function index(): void
    {
        $currentUser = JwtHelper::requirePermission('users', 'read');
        $isDev = JwtHelper::isDeveloper($currentUser);

        $pdo = Database::getConnection();
        $whereSql = $isDev ? '' : 'WHERE r.id != 1 AND LOWER(r.nama_role) NOT LIKE "%super%"';

        $rows = $pdo->query("
            SELECT r.id, r.nama_role, r.deskripsi, r.permissions, r.is_system, r.created_at, r.updated_at,
                   COUNT(u.id) AS user_count
            FROM roles r
            LEFT JOIN users u ON u.role_id = r.id
            $whereSql
            GROUP BY r.id
            ORDER BY r.id ASC
        ")->fetchAll();

        foreach ($rows as &$row) {
            $row['user_count'] = (int) $row['user_count'];
            $row['is_system']  = (int) $row['is_system'];
            $row['permissions'] = JwtHelper::parsePermissions($row['permissions'] ?? null, (string) $row['nama_role']);
        }

        Response::json($rows);
    }

    public static function store(): void
    {
        JwtHelper::requirePermission('users', 'create');
        $body = Response::getJsonBody();

        $nama = trim((string) ($body['nama_role'] ?? ''));
        $deskripsi = trim((string) ($body['deskripsi'] ?? ''));
        $perms = $body['permissions'] ?? [];

        if ($nama === '') {
            Response::error('Nama peran (role) wajib diisi.', 422);
        }

        // Larang pembuatan role Super Admin lagi (khusus developer)
        $cleanName = strtolower(str_replace([' ', '_', '-'], '', $nama));
        if ($cleanName === 'superadmin' || str_contains($cleanName, 'superadmin')) {
            Response::error('Peran Super Admin khusus untuk Developer dan tidak dapat dibuat lagi.', 422);
        }

        $pdo = Database::getConnection();

        // Cek duplikasi nama role
        $check = $pdo->prepare('SELECT id FROM roles WHERE LOWER(nama_role) = LOWER(:n) LIMIT 1');
        $check->execute(['n' => $nama]);
        if ($check->fetch()) {
            Response::error("Peran dengan nama '$nama' sudah ada.", 422);
        }

        $parsedPerms = JwtHelper::parsePermissions($perms, $nama);

        $stmt = $pdo->prepare('
            INSERT INTO roles (nama_role, deskripsi, permissions, is_system)
            VALUES (:nama, :deskripsi, :perms, 0)
        ');
        $stmt->execute([
            'nama'      => $nama,
            'deskripsi' => $deskripsi !== '' ? $deskripsi : null,
            'perms'     => json_encode($parsedPerms),
        ]);

        $id = (int) $pdo->lastInsertId();
        $created = $pdo->query("SELECT * FROM roles WHERE id = $id LIMIT 1")->fetch();
        $created['user_count'] = 0;
        $created['is_system'] = 0;
        $created['permissions'] = $parsedPerms;

        Response::json($created, 'Peran baru berhasil ditambahkan.', 201);
    }

    public static function update(int $id): void
    {
        $currentUser = JwtHelper::requirePermission('users', 'update');
        if ($id === 1 && !JwtHelper::isDeveloper($currentUser)) {
            Response::error('Peran tidak ditemukan.', 404);
        }
        $body = Response::getJsonBody();
        $pdo = Database::getConnection();

        $existing = $pdo->query("SELECT * FROM roles WHERE id = $id LIMIT 1")->fetch();
        if (!$existing) {
            Response::error('Peran tidak ditemukan.', 404);
        }

        $isSystem = (int) $existing['is_system'] === 1;

        $nama = trim((string) ($body['nama_role'] ?? $existing['nama_role']));
        $deskripsi = array_key_exists('deskripsi', $body) ? trim((string) $body['deskripsi']) : $existing['deskripsi'];

        if ($nama === '') {
            Response::error('Nama peran tidak boleh kosong.', 422);
        }

        $cleanName = strtolower(str_replace([' ', '_', '-'], '', $nama));
        if ($id !== 1 && ($cleanName === 'superadmin' || str_contains($cleanName, 'superadmin'))) {
            Response::error('Nama peran Super Admin khusus untuk Developer.', 422);
        }

        // Jika nama diubah, cek duplikasi
        if (strcasecmp($nama, $existing['nama_role']) !== 0) {
            $check = $pdo->prepare('SELECT id FROM roles WHERE LOWER(nama_role) = LOWER(:n) AND id != :id LIMIT 1');
            $check->execute(['n' => $nama, 'id' => $id]);
            if ($check->fetch()) {
                Response::error("Nama peran '$nama' sudah digunakan peran lain.", 422);
            }
        }

        if ($id === 1) {
            // Super Admin system role selalu memiliki full permissions
            $nama = 'Super Admin';
            $parsedPerms = ['keuangan', 'waktu_sholat', 'kajian', 'acara', 'proyek', 'donasi', 'jamaah', 'banner', 'laporan', 'tv_remote', 'users'];
        } else {
            $rawPerms = array_key_exists('permissions', $body) ? $body['permissions'] : $existing['permissions'];
            $parsedPerms = JwtHelper::parsePermissions($rawPerms, $nama);
        }

        $stmt = $pdo->prepare('
            UPDATE roles SET
                nama_role   = :nama,
                deskripsi   = :deskripsi,
                permissions = :perms
            WHERE id = :id
        ');
        $stmt->execute([
            'id'        => $id,
            'nama'      => $nama,
            'deskripsi' => $deskripsi !== '' ? $deskripsi : null,
            'perms'     => json_encode($parsedPerms),
        ]);

        // Sinkronkan nama role di tabel users yang memakai role_id ini
        $sync = $pdo->prepare('UPDATE users SET role = :nama WHERE role_id = :id');
        $sync->execute(['nama' => $nama, 'id' => $id]);

        $updated = $pdo->query("SELECT * FROM roles WHERE id = $id LIMIT 1")->fetch();
        $userCount = (int) $pdo->query("SELECT COUNT(*) FROM users WHERE role_id = $id")->fetchColumn();
        $updated['user_count'] = $userCount;
        $updated['is_system'] = (int) $updated['is_system'];
        $updated['permissions'] = $parsedPerms;

        Response::json($updated, 'Peran dan hak akses berhasil diperbarui.');
    }

    public static function destroy(int $id): void
    {
        $currentUser = JwtHelper::requirePermission('users', 'delete');
        if ($id === 1 && !JwtHelper::isDeveloper($currentUser)) {
            Response::error('Peran tidak ditemukan.', 404);
        }
        $pdo = Database::getConnection();

        $existing = $pdo->query("SELECT * FROM roles WHERE id = $id LIMIT 1")->fetch();
        if (!$existing) {
            Response::error('Peran tidak ditemukan.', 404);
        }

        if ((int) $existing['is_system'] === 1 || $id === 1 || $id === 2) {
            Response::error('Peran sistem bawaan (' . $existing['nama_role'] . ') dilindungi dan tidak dapat dihapus.', 422);
        }

        // Cek apakah masih ada user yang memakai peran ini
        $count = (int) $pdo->query("SELECT COUNT(*) FROM users WHERE role_id = $id")->fetchColumn();
        if ($count > 0) {
            Response::error("Peran ini masih digunakan oleh $count pengguna. Pindahkan pengguna ke peran lain sebelum menghapus peran ini.", 422);
        }

        $stmt = $pdo->prepare('DELETE FROM roles WHERE id = :id');
        $stmt->execute(['id' => $id]);

        Response::json(['id' => $id], 'Peran berhasil dihapus.');
    }
}
