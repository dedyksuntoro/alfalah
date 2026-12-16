<?php
declare(strict_types=1);

class JwtHelper
{
    private static function base64UrlEncode(string $data): string
    {
        return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
    }

    private static function base64UrlDecode(string $data): string
    {
        $remainder = strlen($data) % 4;
        if ($remainder) {
            $data .= str_repeat('=', 4 - $remainder);
        }
        return base64_decode(strtr($data, '-_', '+/'));
    }

    public static function parsePermissions(mixed $raw, string $role = 'takmir'): array
    {
        if ($role === 'super_admin' || $role === 'Super Admin') {
            return ['keuangan', 'waktu_sholat', 'kajian', 'acara', 'proyek', 'donasi', 'jamaah', 'banner', 'laporan', 'tv_remote', 'users'];
        }
        if (is_array($raw)) {
            return array_values(array_unique(array_map('strval', $raw)));
        }
        if (is_string($raw) && $raw !== '') {
            $decoded = json_decode($raw, true);
            if (is_array($decoded)) {
                return array_values(array_unique(array_map('strval', $decoded)));
            }
        }
        if ($role === 'bendahara' || $role === 'Bendahara') {
            return ['keuangan', 'proyek', 'donasi', 'laporan'];
        }
        return ['keuangan', 'waktu_sholat', 'kajian', 'acara', 'proyek', 'donasi', 'jamaah', 'banner', 'laporan', 'tv_remote'];
    }

    public static function generateToken(array $user): string
    {
        $config = require __DIR__ . '/../config/config.php';
        $jwtCfg = $config['jwt'];
        $now = time();

        $header = [
            'alg' => 'HS256',
            'typ' => 'JWT',
        ];

        $perms = self::parsePermissions($user['permissions'] ?? null, (string) ($user['role'] ?? 'takmir'));

        $payload = [
            'iss'  => $jwtCfg['issuer'],
            'iat'  => $now,
            'exp'  => $now + $jwtCfg['expiration'],
            'sub'  => (int) $user['id'],
            'user' => [
                'id'          => (int) $user['id'],
                'nama'        => $user['nama'],
                'username'    => $user['username'],
                'email'       => $user['email'] ?? null,
                'role'        => $user['role'],
                'permissions' => $perms,
            ],
        ];

        if (class_exists('\Firebase\JWT\JWT')) {
            return \Firebase\JWT\JWT::encode($payload, $jwtCfg['secret'], 'HS256');
        }

        $headerEncoded  = self::base64UrlEncode(json_encode($header));
        $payloadEncoded = self::base64UrlEncode(json_encode($payload));
        $signature      = hash_hmac('sha256', "$headerEncoded.$payloadEncoded", $jwtCfg['secret'], true);
        $sigEncoded     = self::base64UrlEncode($signature);

        return "$headerEncoded.$payloadEncoded.$sigEncoded";
    }

    public static function verifyToken(string $token): ?array
    {
        $config = require __DIR__ . '/../config/config.php';
        $secret = $config['jwt']['secret'];

        if (class_exists('\Firebase\JWT\JWT') && class_exists('\Firebase\JWT\Key')) {
            try {
                $decoded = \Firebase\JWT\JWT::decode($token, new \Firebase\JWT\Key($secret, 'HS256'));
                return json_decode(json_encode($decoded), true);
            } catch (\Throwable $e) {
                return null;
            }
        }

        $parts = explode('.', $token);
        if (count($parts) !== 3) {
            return null;
        }

        [$headerEncoded, $payloadEncoded, $sigEncoded] = $parts;
        $expectedSig = self::base64UrlEncode(
            hash_hmac('sha256', "$headerEncoded.$payloadEncoded", $secret, true)
        );

        if (!hash_equals($expectedSig, $sigEncoded)) {
            return null;
        }

        $payload = json_decode(self::base64UrlDecode($payloadEncoded), true);
        if (!is_array($payload)) {
            return null;
        }

        if (isset($payload['exp']) && time() >= (int) $payload['exp']) {
            return null;
        }

        return $payload;
    }

    public static function getBearerToken(): ?string
    {
        $headers = [];
        if (function_exists('getallheaders')) {
            $headers = getallheaders();
        }
        $authHeader = $headers['Authorization']
            ?? $headers['authorization']
            ?? $_SERVER['HTTP_AUTHORIZATION']
            ?? $_SERVER['REDIRECT_HTTP_AUTHORIZATION']
            ?? '';

        if (preg_match('/Bearer\s+(\S+)/i', $authHeader, $matches)) {
            return $matches[1];
        }
        return null;
    }

    public static function requireAuth(): array
    {
        $token = self::getBearerToken();
        if (!$token) {
            Response::error('Sesi login diperlukan. Silakan login terlebih dahulu.', 401);
        }

        $payload = self::verifyToken($token);
        if (!$payload || empty($payload['user'])) {
            Response::error('Token tidak valid atau sudah kedaluwarsa. Silakan login kembali.', 401);
        }

        // Ambil status dan hak akses terbaru dari database (mengutamakan izin dari peran / role)
        $pdo = Database::getConnection();
        $stmt = $pdo->prepare('
            SELECT u.id, u.nama, u.username, u.email, u.role, u.role_id, u.permissions, u.no_hp, u.is_active,
                   r.nama_role, r.permissions AS role_permissions, r.is_system
            FROM users u
            LEFT JOIN roles r ON u.role_id = r.id
            WHERE u.id = :id LIMIT 1
        ');
        $stmt->execute(['id' => (int) $payload['user']['id']]);
        $dbUser = $stmt->fetch();

        if (!$dbUser || (int) $dbUser['is_active'] !== 1) {
            Response::error('Akun Anda sudah tidak aktif. Hubungi Super Admin.', 403);
        }

        $effectivePermsRaw = !empty($dbUser['role_permissions']) ? $dbUser['role_permissions'] : $dbUser['permissions'];
        $dbUser['permissions'] = self::parsePermissions($effectivePermsRaw, (string) ($dbUser['nama_role'] ?? $dbUser['role']));
        return $dbUser;
    }

    public static function isDeveloper(array $user): bool
    {
        $roleName = strtolower(trim((string) ($user['role'] ?? '')));
        $username = strtolower(trim((string) ($user['username'] ?? '')));
        $roleId   = (int) ($user['role_id'] ?? 0);

        return $roleId === 1 || in_array($roleName, ['super_admin', 'super admin', 'superadmin'], true) || $username === 'superadmin';
    }

    public static function isSuperAdmin(array $user): bool
    {
        $roleName = strtolower(trim((string) ($user['role'] ?? '')));
        $username = strtolower(trim((string) ($user['username'] ?? '')));
        $roleId   = (int) ($user['role_id'] ?? 0);
        $perms    = $user['permissions'] ?? [];

        if (in_array($roleName, ['super_admin', 'super admin', 'admin', 'ketua dkm'], true)) {
            return true;
        }
        if (in_array($username, ['superadmin', 'admin'], true)) {
            return true;
        }
        if ($roleId === 1 || $roleId === 2) {
            return true;
        }
        if (is_array($perms) && (in_array('users', $perms, true) || in_array('users:read', $perms, true))) {
            return true;
        }
        return false;
    }

    public static function can(array $user, string $module, string $action = 'read'): bool
    {
        if (self::isSuperAdmin($user)) {
            return true;
        }
        $perms = $user['permissions'] ?? [];
        if (!is_array($perms)) {
            return false;
        }

        // 1. Jika memiliki izin modul penuh (backward-compatible, misal: "keuangan") => semua aksi diizinkan
        if (in_array($module, $perms, true)) {
            return true;
        }

        // 2. Jika aksi 'read' dan akun memiliki salah satu izin pada modul tersebut => boleh read
        if ($action === 'read') {
            foreach ($perms as $p) {
                if (str_starts_with((string) $p, "$module:")) {
                    return true;
                }
            }
        }

        // 3. Izin granular spesifik "module:action" (misal: "keuangan:create", "proyek:delete")
        return in_array("$module:$action", $perms, true);
    }

    public static function requirePermission(string $module, string $action = 'read'): array
    {
        $user = self::requireAuth();
        if (!self::can($user, $module, $action)) {
            $actionNames = [
                'read'   => 'melihat data',
                'create' => 'menambah data baru',
                'update' => 'mengubah/edit data',
                'delete' => 'menghapus data',
            ];
            $actText = $actionNames[$action] ?? $action;
            Response::error("Anda tidak memiliki hak akses untuk $actText pada modul '$module'.", 403);
        }
        return $user;
    }

    public static function requireModule(string $module): array
    {
        return self::requirePermission($module, 'read');
    }

    public static function requireSuperAdmin(): array
    {
        $user = self::requireAuth();
        if (!self::isSuperAdmin($user)) {
            Response::error('Hanya Administrator yang dapat mengelola akun dan hak akses pengurus.', 403);
        }
        return $user;
    }
}

