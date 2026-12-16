<?php
declare(strict_types=1);

require_once __DIR__ . '/../core/Response.php';
require_once __DIR__ . '/../core/Database.php';
require_once __DIR__ . '/../core/JwtHelper.php';

class UserController
{
    public static function index(): void
    {
        $currentUser = JwtHelper::requirePermission('users', 'read');
        $isDev = JwtHelper::isDeveloper($currentUser);

        $pdo = Database::getConnection();
        $whereSql = $isDev ? '' : 'WHERE (u.role_id != 1 OR u.role_id IS NULL) AND u.username != "superadmin"';

        $rows = $pdo->query("
            SELECT u.id, u.nama, u.username, u.email, u.role, u.role_id, u.permissions, u.no_hp, u.is_active, u.created_at,
                   r.nama_role, r.permissions AS role_permissions, r.is_system
            FROM users u
            LEFT JOIN roles r ON u.role_id = r.id
            $whereSql
            ORDER BY u.id ASC
        ")->fetchAll();

        foreach ($rows as &$row) {
            $effectivePermsRaw = !empty($row['role_permissions']) ? $row['role_permissions'] : $row['permissions'];
            $row['permissions'] = JwtHelper::parsePermissions($effectivePermsRaw, (string) ($row['nama_role'] ?? $row['role']));
            $row['role_name']   = $row['nama_role'] ?? $row['role'];
            $row['role_id']     = isset($row['role_id']) ? (int) $row['role_id'] : null;
        }

        Response::json($rows);
    }

    public static function store(): void
    {
        $currentUser = JwtHelper::requirePermission('users', 'create');
        $body = Response::getJsonBody();

        $nama     = trim((string) ($body['nama'] ?? ''));
        $username = trim((string) ($body['username'] ?? ''));
        $password = (string) ($body['password'] ?? '');

        if ($nama === '' || $username === '' || $password === '') {
            Response::error('Nama, username, dan password wajib diisi.', 422);
        }

        $pdo = Database::getConnection();
        $check = $pdo->prepare('SELECT id FROM users WHERE username = :u LIMIT 1');
        $check->execute(['u' => $username]);
        if ($check->fetch()) {
            Response::error("Username '$username' sudah digunakan.", 422);
        }

        $roleId   = isset($body['role_id']) ? (int) $body['role_id'] : null;
        $roleName = (string) ($body['role'] ?? 'Takmir Operasional');

        if ($roleId) {
            $rStmt = $pdo->prepare('SELECT id, nama_role FROM roles WHERE id = :id LIMIT 1');
            $rStmt->execute(['id' => $roleId]);
            if ($rFound = $rStmt->fetch()) {
                $roleName = $rFound['nama_role'];
            }
        } else {
            $rCheck = $pdo->prepare('SELECT id, nama_role FROM roles WHERE LOWER(nama_role) = LOWER(:r) LIMIT 1');
            $rCheck->execute(['r' => $roleName]);
            if ($rFound = $rCheck->fetch()) {
                $roleId   = (int) $rFound['id'];
                $roleName = $rFound['nama_role'];
            }
        }

        // Jangan izinkan membuat user Super Admin kecuali oleh developer sendiri
        $isCurrentDev = (int)($currentUser['role_id'] ?? 0) === 1 || (string)$currentUser['username'] === 'superadmin';
        if ($roleId === 1 && !$isCurrentDev) {
            Response::error('Peran Super Admin khusus untuk Developer dan tidak dapat ditetapkan.', 403);
        }

        $hash = password_hash($password, PASSWORD_BCRYPT);

        $stmt = $pdo->prepare('
            INSERT INTO users (nama, username, email, password_hash, role, role_id, no_hp, is_active)
            VALUES (:nama, :username, :email, :hash, :role, :role_id, :no_hp, :is_active)
        ');
        $stmt->execute([
            'nama'      => $nama,
            'username'  => $username,
            'email'     => !empty($body['email']) ? trim((string) $body['email']) : null,
            'hash'      => $hash,
            'role'      => $roleName,
            'role_id'   => $roleId,
            'no_hp'     => $body['no_hp'] ?? null,
            'is_active' => isset($body['is_active']) ? (int) $body['is_active'] : 1,
        ]);

        $id = (int) $pdo->lastInsertId();
        $created = $pdo->query("
            SELECT u.id, u.nama, u.username, u.email, u.role, u.role_id, u.no_hp, u.is_active,
                   r.nama_role, r.permissions AS role_permissions
            FROM users u
            LEFT JOIN roles r ON u.role_id = r.id
            WHERE u.id = $id
        ")->fetch();

        $created['permissions'] = JwtHelper::parsePermissions($created['role_permissions'] ?? null, (string) ($created['nama_role'] ?? $created['role']));
        $created['role_name']   = $created['nama_role'] ?? $created['role'];
        $created['role_id']     = isset($created['role_id']) ? (int) $created['role_id'] : null;

        Response::json($created, 'Akun pengguna berhasil ditambahkan.', 201);
    }

    public static function update(int $id): void
    {
        $currentUser = JwtHelper::requirePermission('users', 'update');
        $body = Response::getJsonBody();
        $pdo = Database::getConnection();

        $existing = $pdo->query("SELECT * FROM users WHERE id = $id LIMIT 1")->fetch();
        if (!$existing) {
            Response::error('Akun pengguna tidak ditemukan.', 404);
        }

        $isExistingDev = (int)($existing['role_id'] ?? 0) === 1 || (string)$existing['username'] === 'superadmin';
        if ($isExistingDev && !JwtHelper::isDeveloper($currentUser)) {
            Response::error('Akun pengguna tidak ditemukan.', 404);
        }

        $roleId   = array_key_exists('role_id', $body) ? (int) $body['role_id'] : (int) ($existing['role_id'] ?? 0);
        $roleName = (string) ($body['role'] ?? $existing['role']);

        if ($roleId > 0) {
            $rStmt = $pdo->prepare('SELECT id, nama_role FROM roles WHERE id = :id LIMIT 1');
            $rStmt->execute(['id' => $roleId]);
            if ($rFound = $rStmt->fetch()) {
                $roleName = $rFound['nama_role'];
            }
        }

        // Jangan izinkan menetapkan user ke Super Admin jika bukan developer
        $isCurrentDev = (int)($currentUser['role_id'] ?? 0) === 1 || (string)$currentUser['username'] === 'superadmin';
        if ($roleId === 1 && (int)($existing['role_id'] ?? 0) !== 1 && !$isCurrentDev) {
            Response::error('Peran Super Admin khusus untuk Developer dan tidak dapat ditetapkan.', 403);
        }

        $stmt = $pdo->prepare('
            UPDATE users SET
                nama      = COALESCE(:nama, nama),
                username  = COALESCE(:username, username),
                email     = COALESCE(:email, email),
                role      = :role,
                role_id   = :role_id,
                no_hp     = COALESCE(:no_hp, no_hp),
                is_active = COALESCE(:is_active, is_active)
            WHERE id = :id
        ');
        $stmt->execute([
            'id'        => $id,
            'nama'      => $body['nama'] ?? null,
            'username'  => $body['username'] ?? null,
            'email'     => $body['email'] ?? null,
            'role'      => $roleName,
            'role_id'   => $roleId > 0 ? $roleId : null,
            'no_hp'     => $body['no_hp'] ?? null,
            'is_active' => isset($body['is_active']) ? (int) $body['is_active'] : null,
        ]);

        if (!empty($body['password'])) {
            $hash = password_hash((string) $body['password'], PASSWORD_BCRYPT);
            $pwStmt = $pdo->prepare('UPDATE users SET password_hash = :h WHERE id = :id');
            $pwStmt->execute(['h' => $hash, 'id' => $id]);
        }

        $updated = $pdo->query("
            SELECT u.id, u.nama, u.username, u.email, u.role, u.role_id, u.no_hp, u.is_active,
                   r.nama_role, r.permissions AS role_permissions
            FROM users u
            LEFT JOIN roles r ON u.role_id = r.id
            WHERE u.id = $id
        ")->fetch();

        $updated['permissions'] = JwtHelper::parsePermissions($updated['role_permissions'] ?? null, (string) ($updated['nama_role'] ?? $updated['role']));
        $updated['role_name']   = $updated['nama_role'] ?? $updated['role'];
        $updated['role_id']     = isset($updated['role_id']) ? (int) $updated['role_id'] : null;

        Response::json($updated, 'Data pengguna dan peran berhasil diperbarui.');
    }

    public static function destroy(int $id): void
    {
        $current = JwtHelper::requirePermission('users', 'delete');
        if ((int) $current['id'] === $id) {
            Response::error('Tidak dapat menghapus akun Anda sendiri yang sedang aktif.', 422);
        }

        $pdo = Database::getConnection();
        $target = $pdo->query("SELECT * FROM users WHERE id = $id LIMIT 1")->fetch();
        if (!$target) {
            Response::error('Akun pengguna tidak ditemukan.', 404);
        }

        // Lindungi akun Super Admin developer
        if ((int) ($target['role_id'] ?? 0) === 1 || $target['username'] === 'superadmin') {
            Response::error('Akun Super Admin Developer tidak dapat dihapus.', 422);
        }

        $stmt = $pdo->prepare('DELETE FROM users WHERE id = :id');
        $stmt->execute(['id' => $id]);
        Response::json(['id' => $id], 'Akun pengguna berhasil dihapus.');
    }
}
