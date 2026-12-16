<?php
declare(strict_types=1);

class AuthController
{
    public static function login(): void
    {
        $body = Response::getJsonBody();
        $identity = trim((string) ($body['username'] ?? $body['email'] ?? ''));
        $password = (string) ($body['password'] ?? '');

        if ($identity === '' || $password === '') {
            Response::error('Username/Email dan Password wajib diisi.', 422);
        }

        $pdo = Database::getConnection();
        $stmt = $pdo->prepare('
            SELECT u.*, r.nama_role, r.permissions AS role_permissions, r.is_system
            FROM users u
            LEFT JOIN roles r ON u.role_id = r.id
            WHERE (u.username = :id1 OR u.email = :id2) AND u.is_active = 1 LIMIT 1
        ');
        $stmt->execute(['id1' => $identity, 'id2' => $identity]);
        $user = $stmt->fetch();

        if (!$user || !password_verify($password, $user['password_hash'])) {
            Response::error('Username atau password salah.', 401);
        }

        $effectivePermsRaw = !empty($user['role_permissions']) ? $user['role_permissions'] : $user['permissions'];
        $user['permissions'] = JwtHelper::parsePermissions($effectivePermsRaw, (string) ($user['nama_role'] ?? $user['role']));

        $token = JwtHelper::generateToken($user);

        unset($user['password_hash']);
        Response::json([
            'token' => $token,
            'user'  => $user,
        ], 'Login berhasil.');
    }

    public static function me(): void
    {
        $authUser = JwtHelper::requireAuth();
        Response::json($authUser);
    }

    public static function getMasjidProfile(): void
    {
        $pdo = Database::getConnection();
        $profile = $pdo->query('SELECT * FROM masjid_profile WHERE id = 1 LIMIT 1')->fetch();
        if ($profile) {
            $profile['has_qris'] = !empty($profile['qris_data']) ? 1 : 0;
            unset($profile['qris_data']);
        }
        Response::json($profile ?: []);
    }

    public static function qrisImage(): void
    {
        $pdo = Database::getConnection();
        $row = $pdo->query('SELECT qris_mime, qris_data FROM masjid_profile WHERE id = 1 LIMIT 1')->fetch();
        if (!$row || empty($row['qris_data'])) {
            http_response_code(404);
            header('Content-Type: text/plain; charset=utf-8');
            echo 'Gambar QRIS belum diatur.';
            exit;
        }

        $raw = (string) $row['qris_data'];
        if (str_contains($raw, ',')) {
            $parts = explode(',', $raw, 2);
            $raw = $parts[1];
        }
        $binary = base64_decode($raw, true);
        if ($binary === false) {
            http_response_code(500);
            echo 'Data QRIS rusak.';
            exit;
        }

        $mime = !empty($row['qris_mime']) ? $row['qris_mime'] : 'image/png';
        header('Access-Control-Allow-Origin: *');
        header('Content-Type: ' . $mime);
        header('Content-Length: ' . strlen($binary));
        header('Cache-Control: public, max-age=3600');
        echo $binary;
        exit;
    }

    public static function updateMasjidProfile(): void
    {
        JwtHelper::requireAuth();
        $body = Response::getJsonBody();
        $pdo = Database::getConnection();

        $bankNama   = isset($body['bank_nama']) ? trim((string) $body['bank_nama']) : null;
        $bankNomor  = isset($body['bank_nomor']) ? trim((string) $body['bank_nomor']) : null;
        $bankAtasNama = isset($body['bank_atas_nama']) ? trim((string) $body['bank_atas_nama']) : null;

        $rekeningInfaq = isset($body['rekening_infaq']) ? trim((string) $body['rekening_infaq']) : null;
        if (($bankNama !== null || $bankNomor !== null || $bankAtasNama !== null) && empty($rekeningInfaq)) {
            $parts = [];
            if (!empty($bankNama)) $parts[] = $bankNama;
            if (!empty($bankNomor)) $parts[] = $bankNomor;
            $rekeningInfaq = implode(' ', $parts);
            if (!empty($bankAtasNama)) {
                $rekeningInfaq .= ($rekeningInfaq !== '' ? ' a.n. ' : '') . $bankAtasNama;
            }
        }

        $stmt = $pdo->prepare('
            UPDATE masjid_profile SET
                nama_masjid    = COALESCE(:nama_masjid, nama_masjid),
                alamat         = COALESCE(:alamat, alamat),
                kota           = COALESCE(:kota, kota),
                provinsi       = COALESCE(:provinsi, provinsi),
                latitude       = COALESCE(:latitude, latitude),
                longitude      = COALESCE(:longitude, longitude),
                rekening_infaq = COALESCE(:rekening_infaq, rekening_infaq),
                bank_nama      = COALESCE(:bank_nama, bank_nama),
                bank_nomor     = COALESCE(:bank_nomor, bank_nomor),
                bank_atas_nama = COALESCE(:bank_atas_nama, bank_atas_nama),
                kontak_wa      = COALESCE(:kontak_wa, kontak_wa)
            WHERE id = 1
        ');
        $stmt->execute([
            'nama_masjid'    => $body['nama_masjid'] ?? null,
            'alamat'         => $body['alamat'] ?? null,
            'kota'           => $body['kota'] ?? null,
            'provinsi'       => $body['provinsi'] ?? null,
            'latitude'       => isset($body['latitude']) ? (float) $body['latitude'] : null,
            'longitude'      => isset($body['longitude']) ? (float) $body['longitude'] : null,
            'rekening_infaq' => $rekeningInfaq,
            'bank_nama'      => $bankNama,
            'bank_nomor'     => $bankNomor,
            'bank_atas_nama' => $bankAtasNama,
            'kontak_wa'      => $body['kontak_wa'] ?? null,
        ]);

        // Penanganan unggah atau hapus gambar QRIS
        if (!empty($body['remove_qris'])) {
            $pdo->exec("UPDATE masjid_profile SET qris_url = NULL, qris_data = NULL WHERE id = 1");
            $pdo->exec("UPDATE tv_config SET command_counter = command_counter + 1 WHERE id = 1");
        } elseif (!empty($body['qris_base64'])) {
            $qrisB64 = trim((string) $body['qris_base64']);
            if (str_contains($qrisB64, ',')) {
                $parts = explode(',', $qrisB64, 2);
                $qrisB64 = $parts[1];
            }
            $decoded = base64_decode($qrisB64, true);
            if ($decoded !== false && strlen($decoded) >= 64) {
                $mime = trim((string) ($body['qris_mime'] ?? 'image/jpeg'));
                if (function_exists('getimagesizefromstring')) {
                    $info = @getimagesizefromstring($decoded);
                    if (is_array($info) && !empty($info['mime'])) {
                        $mime = $info['mime'];
                    }
                }
                if (function_exists('imagecreatefromstring') && function_exists('imagejpeg') && strlen($decoded) > 200000) {
                    $src = @imagecreatefromstring($decoded);
                    if ($src !== false) {
                        $srcW = imagesx($src);
                        $srcH = imagesy($src);
                        $maxDim = 700;
                        $dstW = $srcW;
                        $dstH = $srcH;
                        if ($srcW > $maxDim || $srcH > $maxDim) {
                            $scale = min($maxDim / $srcW, $maxDim / $srcH);
                            $dstW = (int) round($srcW * $scale);
                            $dstH = (int) round($srcH * $scale);
                        }
                        $dst = imagecreatetruecolor($dstW, $dstH);
                        $white = imagecolorallocate($dst, 255, 255, 255);
                        imagefill($dst, 0, 0, $white);
                        imagecopyresampled($dst, $src, 0, 0, 0, 0, $dstW, $dstH, $srcW, $srcH);
                        ob_start();
                        imagejpeg($dst, null, 88);
                        $jpg = ob_get_clean();
                        imagedestroy($src);
                        imagedestroy($dst);
                        if (is_string($jpg) && strlen($jpg) > 64) {
                            $qrisB64 = base64_encode($jpg);
                            $mime = 'image/jpeg';
                        }
                    }
                }
                $updQ = $pdo->prepare("UPDATE masjid_profile SET qris_url = 'active', qris_mime = :m, qris_data = :d WHERE id = 1");
                $updQ->execute(['m' => $mime, 'd' => $qrisB64]);
                $pdo->exec("UPDATE tv_config SET command_counter = command_counter + 1 WHERE id = 1");
            }
        }

        // Sinkronkan juga koordinat ke waktu_sholat_config jika diisi
        if (isset($body['latitude'], $body['longitude'])) {
            $sync = $pdo->prepare('UPDATE waktu_sholat_config SET latitude = :lat, longitude = :lng WHERE id = 1');
            $sync->execute([
                'lat' => (float) $body['latitude'],
                'lng' => (float) $body['longitude'],
            ]);
        }

        $updated = $pdo->query('SELECT * FROM masjid_profile WHERE id = 1 LIMIT 1')->fetch();
        if ($updated) {
            $updated['has_qris'] = !empty($updated['qris_data']) ? 1 : 0;
            unset($updated['qris_data']);
        }
        Response::json($updated, 'Profil masjid berhasil diperbarui.');
    }

    public static function changePassword(): void
    {
        $authUser = JwtHelper::requireAuth();
        $body = Response::getJsonBody();

        $oldPassword = (string) ($body['old_password'] ?? $body['current_password'] ?? '');
        $newPassword = (string) ($body['new_password'] ?? '');
        $confirmPassword = (string) ($body['confirm_password'] ?? $body['new_password_confirmation'] ?? '');

        if ($oldPassword === '' || $newPassword === '') {
            Response::error('Password lama dan password baru wajib diisi.', 422);
        }

        if (strlen($newPassword) < 6) {
            Response::error('Password baru minimal 6 karakter.', 422);
        }

        if ($confirmPassword !== '' && $newPassword !== $confirmPassword) {
            Response::error('Konfirmasi password baru tidak cocok.', 422);
        }

        $pdo = Database::getConnection();
        $stmt = $pdo->prepare('SELECT id, password_hash FROM users WHERE id = :id LIMIT 1');
        $stmt->execute(['id' => $authUser['id']]);
        $user = $stmt->fetch();

        if (!$user || !password_verify($oldPassword, $user['password_hash'])) {
            Response::error('Password lama tidak sesuai.', 401);
        }

        $newHash = password_hash($newPassword, PASSWORD_DEFAULT);
        $updateStmt = $pdo->prepare('UPDATE users SET password_hash = :hash, updated_at = NOW() WHERE id = :id');
        $updateStmt->execute([
            'hash' => $newHash,
            'id'   => $user['id'],
        ]);

        Response::json(null, 'Password berhasil diperbarui.');
    }
}

