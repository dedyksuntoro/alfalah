<?php
declare(strict_types=1);

class BannerController
{
    private static function optimizeBannerImage(string $decoded, int &$lebar, int &$tinggi, string &$mimeType): string
    {
        if (function_exists('getimagesizefromstring')) {
            $info = @getimagesizefromstring($decoded);
            if (is_array($info) && isset($info[0], $info[1])) {
                $lebar = (int) $info[0];
                $tinggi = (int) $info[1];
                if (!empty($info['mime'])) {
                    $mimeType = $info['mime'];
                }
            }
        }

        // Jika ekstensi GD aktif dan file bukan JPEG yang sudah terkompresi (< 300 KB), kompres ke JPEG kualitas 85%
        if (function_exists('imagecreatefromstring') && function_exists('imagejpeg')) {
            if ($mimeType !== 'image/jpeg' || strlen($decoded) > 300000 || $lebar > 1280) {
                $src = @imagecreatefromstring($decoded);
                if ($src !== false) {
                    $srcW = imagesx($src);
                    $srcH = imagesy($src);
                    $dstW = $srcW;
                    $dstH = $srcH;
                    if ($srcW > 1280) {
                        $dstW = 1280;
                        $dstH = (int) round($srcH * (1280 / $srcW));
                    }
                    $dst = imagecreatetruecolor($dstW, $dstH);
                    $bg = imagecolorallocate($dst, 2, 44, 34);
                    imagefill($dst, 0, 0, $bg);
                    imagecopyresampled($dst, $src, 0, 0, 0, 0, $dstW, $dstH, $srcW, $srcH);
                    ob_start();
                    imagejpeg($dst, null, 85);
                    $jpegBytes = ob_get_clean();
                    imagedestroy($src);
                    imagedestroy($dst);
                    if (is_string($jpegBytes) && strlen($jpegBytes) > 64) {
                        $lebar = $dstW;
                        $tinggi = $dstH;
                        $mimeType = 'image/jpeg';
                        return base64_encode($jpegBytes);
                    }
                }
            }
        }

        return base64_encode($decoded);
    }

    public static function index(): void
    {
        JwtHelper::requirePermission('banner', 'read');
        $pdo = Database::getConnection();

        $rows = $pdo->query("
            SELECT id, judul, deskripsi, ukuran, lebar, tinggi, mime_type,
                   tampilkan_teks, urutan, tampil_di_tv, status, created_at, updated_at
            FROM banners
            ORDER BY urutan ASC, id DESC
        ")->fetchAll();

        foreach ($rows as &$r) {
            $r['id'] = (int) $r['id'];
            $r['lebar'] = (int) ($r['lebar'] ?? 1280);
            $r['tinggi'] = (int) ($r['tinggi'] ?? 720);
            $r['tampilkan_teks'] = (int) ($r['tampilkan_teks'] ?? 1);
            $r['urutan'] = (int) ($r['urutan'] ?? 0);
            $r['tampil_di_tv'] = (int) ($r['tampil_di_tv'] ?? 1);
        }

        Response::json($rows);
    }

    public static function image(int $id): void
    {
        $pdo = Database::getConnection();
        $stmt = $pdo->prepare('SELECT mime_type, image_data, updated_at FROM banners WHERE id = :id LIMIT 1');
        $stmt->execute(['id' => $id]);
        $row = $stmt->fetch();

        if (!$row || empty($row['image_data'])) {
            http_response_code(404);
            header('Content-Type: text/plain; charset=utf-8');
            echo 'Banner tidak ditemukan.';
            exit;
        }

        $raw = (string) $row['image_data'];
        if (str_contains($raw, ',')) {
            $parts = explode(',', $raw, 2);
            $raw = $parts[1];
        }

        $binary = base64_decode($raw, true);
        if ($binary === false) {
            http_response_code(500);
            echo 'Data gambar rusak.';
            exit;
        }

        $mime = !empty($row['mime_type']) ? $row['mime_type'] : 'image/png';
        header('Access-Control-Allow-Origin: *');
        header('Content-Type: ' . $mime);
        header('Content-Length: ' . strlen($binary));
        header('Cache-Control: public, max-age=3600');
        echo $binary;
        exit;
    }

    public static function store(): void
    {
        JwtHelper::requirePermission('banner', 'create');
        $body = Response::getJsonBody();
        $pdo = Database::getConnection();

        $judul = trim((string) ($body['judul'] ?? ''));
        $deskripsi = trim((string) ($body['deskripsi'] ?? ''));
        $imageBase64 = trim((string) ($body['image_base64'] ?? ''));
        $mimeType = trim((string) ($body['mime_type'] ?? 'image/png'));
        $lebar = (int) ($body['lebar'] ?? 1280);
        $tinggi = (int) ($body['tinggi'] ?? 720);
        $ukuran = trim((string) ($body['ukuran'] ?? "{$lebar}x{$tinggi} (16:9)"));
        $tampilkanTeks = 0;
        $urutan = (int) ($body['urutan'] ?? 1);
        $tampilDiTv = isset($body['tampil_di_tv']) ? ((int) $body['tampil_di_tv'] ? 1 : 0) : 1;
        $status = trim((string) ($body['status'] ?? 'aktif'));

        if ($judul === '') {
            $judul = 'Banner TV';
        }
        if ($imageBase64 === '') {
            Response::error('Gambar banner wajib dipilih dan diunggah.', 422);
        }

        if (str_contains($imageBase64, ',')) {
            $parts = explode(',', $imageBase64, 2);
            $imageBase64 = $parts[1];
        }

        $decoded = base64_decode($imageBase64, true);
        if ($decoded === false || strlen($decoded) < 64) {
            Response::error('Format file gambar tidak valid.', 422);
        }

        $imageBase64 = self::optimizeBannerImage($decoded, $lebar, $tinggi, $mimeType);
        $ukuran = "{$lebar}x{$tinggi} px";

        $stmt = $pdo->prepare('
            INSERT INTO banners (
                judul, deskripsi, ukuran, lebar, tinggi, mime_type,
                image_data, tampilkan_teks, urutan, tampil_di_tv, status
            ) VALUES (
                :judul, :deskripsi, :ukuran, :lebar, :tinggi, :mime,
                :img, :teks, :urutan, :tv, :status
            )
        ');
        $stmt->execute([
            'judul'     => $judul,
            'deskripsi' => $deskripsi !== '' ? $deskripsi : null,
            'ukuran'    => $ukuran,
            'lebar'     => $lebar,
            'tinggi'    => $tinggi,
            'mime'      => $mimeType,
            'img'       => $imageBase64,
            'teks'      => $tampilkanTeks,
            'urutan'    => $urutan,
            'tv'        => $tampilDiTv,
            'status'    => $status,
        ]);

        // Bump command_counter di tv_config agar TV segera menyegarkan daftar banner
        $pdo->exec('UPDATE tv_config SET command_counter = command_counter + 1 WHERE id = 1');

        $id = (int) $pdo->lastInsertId();
        $created = $pdo->query("
            SELECT id, judul, deskripsi, ukuran, lebar, tinggi, mime_type,
                   tampilkan_teks, urutan, tampil_di_tv, status, created_at, updated_at
            FROM banners WHERE id = $id LIMIT 1
        ")->fetch();

        Response::json($created, 'Banner informasi TV berhasil diunggah.', 201);
    }

    public static function update(int $id): void
    {
        JwtHelper::requirePermission('banner', 'update');
        $body = Response::getJsonBody();
        $pdo = Database::getConnection();

        $existing = $pdo->query("
            SELECT id, judul, deskripsi, ukuran, lebar, tinggi, mime_type,
                   tampilkan_teks, urutan, tampil_di_tv, status
            FROM banners WHERE id = $id LIMIT 1
        ")->fetch();

        if (!$existing) {
            Response::error('Banner tidak ditemukan.', 404);
        }

        $judul = array_key_exists('judul', $body) ? trim((string) $body['judul']) : $existing['judul'];
        $deskripsi = array_key_exists('deskripsi', $body) ? trim((string) $body['deskripsi']) : (string) ($existing['deskripsi'] ?? '');
        $tampilkanTeks = array_key_exists('tampilkan_teks', $body) ? ((int) $body['tampilkan_teks'] ? 1 : 0) : (int) $existing['tampilkan_teks'];
        $urutan = array_key_exists('urutan', $body) ? (int) $body['urutan'] : (int) $existing['urutan'];
        $tampilDiTv = array_key_exists('tampil_di_tv', $body) ? ((int) $body['tampil_di_tv'] ? 1 : 0) : (int) $existing['tampil_di_tv'];
        $status = array_key_exists('status', $body) ? trim((string) $body['status']) : $existing['status'];
        $lebar = (int) ($body['lebar'] ?? $existing['lebar']);
        $tinggi = (int) ($body['tinggi'] ?? $existing['tinggi']);
        $mimeType = (string) ($body['mime_type'] ?? $existing['mime_type']);
        $ukuran = (string) ($body['ukuran'] ?? $existing['ukuran']);

        if ($judul === '') {
            $judul = 'Banner TV';
        }

        $imageBase64 = trim((string) ($body['image_base64'] ?? ''));
        if ($imageBase64 !== '') {
            if (str_contains($imageBase64, ',')) {
                $parts = explode(',', $imageBase64, 2);
                $imageBase64 = $parts[1];
            }
            $decoded = base64_decode($imageBase64, true);
            if ($decoded === false || strlen($decoded) < 64) {
                Response::error('Format file gambar tidak valid.', 422);
            }
            $imageBase64 = self::optimizeBannerImage($decoded, $lebar, $tinggi, $mimeType);
            $ukuran = "{$lebar}x{$tinggi} px";

            $stmt = $pdo->prepare('
                UPDATE banners SET
                    judul          = :judul,
                    deskripsi      = :deskripsi,
                    ukuran         = :ukuran,
                    lebar          = :lebar,
                    tinggi         = :tinggi,
                    mime_type      = :mime,
                    image_data     = :img,
                    tampilkan_teks = :teks,
                    urutan         = :urutan,
                    tampil_di_tv   = :tv,
                    status         = :status
                WHERE id = :id
            ');
            $stmt->execute([
                'judul'     => $judul,
                'deskripsi' => $deskripsi !== '' ? $deskripsi : null,
                'ukuran'    => $ukuran,
                'lebar'     => $lebar,
                'tinggi'    => $tinggi,
                'mime'      => $mimeType,
                'img'       => $imageBase64,
                'teks'      => $tampilkanTeks,
                'urutan'    => $urutan,
                'tv'        => $tampilDiTv,
                'status'    => $status,
                'id'        => $id,
            ]);
        } else {
            $stmt = $pdo->prepare('
                UPDATE banners SET
                    judul          = :judul,
                    deskripsi      = :deskripsi,
                    tampilkan_teks = :teks,
                    urutan         = :urutan,
                    tampil_di_tv   = :tv,
                    status         = :status
                WHERE id = :id
            ');
            $stmt->execute([
                'judul'     => $judul,
                'deskripsi' => $deskripsi !== '' ? $deskripsi : null,
                'teks'      => $tampilkanTeks,
                'urutan'    => $urutan,
                'tv'        => $tampilDiTv,
                'status'    => $status,
                'id'        => $id,
            ]);
        }

        $pdo->exec('UPDATE tv_config SET command_counter = command_counter + 1 WHERE id = 1');

        $updated = $pdo->query("
            SELECT id, judul, deskripsi, ukuran, lebar, tinggi, mime_type,
                   tampilkan_teks, urutan, tampil_di_tv, status, created_at, updated_at
            FROM banners WHERE id = $id LIMIT 1
        ")->fetch();

        Response::json($updated, 'Banner berhasil diperbarui.');
    }

    public static function destroy(int $id): void
    {
        JwtHelper::requirePermission('banner', 'delete');
        $pdo = Database::getConnection();

        $stmt = $pdo->prepare('DELETE FROM banners WHERE id = :id');
        $stmt->execute(['id' => $id]);

        $pdo->exec('UPDATE tv_config SET command_counter = command_counter + 1 WHERE id = 1');

        Response::json(['id' => $id], 'Banner berhasil dihapus.');
    }
}

