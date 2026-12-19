<?php
declare(strict_types=1);

class ImageHelper
{
    private const ALLOWED_TABLES = ['kajian', 'acara', 'proyek', 'donasi'];

    /**
     * Simpan atau hapus gambar base64 pada tabel item web (kompresi server-side ke maks 800x500 JPEG).
     */
    public static function handleUpload(PDO $pdo, string $table, int $id, array $body): void
    {
        if (!in_array($table, self::ALLOWED_TABLES, true) || $id <= 0) {
            return;
        }

        if (!empty($body['remove_image'])) {
            $pdo->prepare("UPDATE `$table` SET image_mime = NULL, image_data = NULL WHERE id = :id")->execute(['id' => $id]);
            return;
        }

        $rawB64 = trim((string) ($body['image_base64'] ?? ''));
        if ($rawB64 === '') {
            return;
        }

        if (str_contains($rawB64, ',')) {
            $rawB64 = explode(',', $rawB64, 2)[1];
        }
        $decoded = base64_decode($rawB64, true);
        if ($decoded === false || strlen($decoded) < 64) {
            Response::error('Format gambar tidak valid.', 422);
        }

        $mime = trim((string) ($body['image_mime'] ?? 'image/jpeg'));
        if (function_exists('imagecreatefromstring') && function_exists('imagejpeg')) {
            $src = @imagecreatefromstring($decoded);
            if ($src !== false) {
                $w = imagesx($src);
                $h = imagesy($src);
                $maxW = 800;
                $maxH = 500;
                if ($w > $maxW || $h > $maxH) {
                    $ratio = min($maxW / $w, $maxH / $h);
                    $nw = max(1, (int) round($w * $ratio));
                    $nh = max(1, (int) round($h * $ratio));
                    $dst = imagecreatetruecolor($nw, $nh);
                    imagecopyresampled($dst, $src, 0, 0, 0, 0, $nw, $nh, $w, $h);
                    imagedestroy($src);
                    $src = $dst;
                }
                ob_start();
                imagejpeg($src, null, 85);
                $compressed = ob_get_clean();
                imagedestroy($src);
                if (is_string($compressed) && $compressed !== '') {
                    $rawB64 = base64_encode($compressed);
                    $mime = 'image/jpeg';
                }
            }
        }

        $stmt = $pdo->prepare("UPDATE `$table` SET image_mime = :mime, image_data = :data WHERE id = :id");
        $stmt->execute(['mime' => $mime, 'data' => $rawB64, 'id' => $id]);
    }

    /**
     * Strip kolom image_data dari list JSON dan tambahkan has_image (1/0).
     */
    public static function sanitizeRows(array $rows): array
    {
        foreach ($rows as &$r) {
            if (is_array($r)) {
                $r['has_image'] = !empty($r['image_data']) ? 1 : 0;
                unset($r['image_data']);
            }
        }
        return $rows;
    }

    /**
     * Sajikan gambar biner dari tabel item untuk website.
     */
    public static function serve(string $table, int $id): never
    {
        if (!in_array($table, self::ALLOWED_TABLES, true) || $id <= 0) {
            Response::error('Gambar tidak ditemukan.', 404);
        }
        $pdo = Database::getConnection();
        $stmt = $pdo->prepare("SELECT image_mime, image_data FROM `$table` WHERE id = :id LIMIT 1");
        $stmt->execute(['id' => $id]);
        $row = $stmt->fetch();
        if (!$row || empty($row['image_data'])) {
            Response::error('Gambar tidak tersedia.', 404);
        }

        $bin = base64_decode((string) $row['image_data'], true);
        if ($bin === false) {
            Response::error('Data gambar rusak.', 500);
        }

        header('Content-Type: ' . ($row['image_mime'] ?: 'image/jpeg'));
        header('Cache-Control: public, max-age=3600');
        header('Content-Length: ' . strlen($bin));
        echo $bin;
        exit;
    }
}
