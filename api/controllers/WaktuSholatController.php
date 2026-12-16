<?php
declare(strict_types=1);

class WaktuSholatController
{
    public static function index(): void
    {
        JwtHelper::requirePermission('waktu_sholat', 'read');
        $pdo = Database::getConnection();
        $config = $pdo->query('SELECT * FROM waktu_sholat_config WHERE id = 1 LIMIT 1')->fetch();
        if (!$config) {
            Response::error('Konfigurasi waktu sholat belum diinisialisasi.', 404);
        }

        $tanggal = $_GET['tanggal'] ?? date('Y-m-d');
        $result = PrayerTimeCalculator::getTodaySchedule($config, $tanggal);
        Response::json($result);
    }

    public static function update(): void
    {
        JwtHelper::requirePermission('waktu_sholat', 'update');
        $body = Response::getJsonBody();
        $pdo = Database::getConnection();

        $fields = [
            'mode', 'metode_hisab', 'latitude', 'longitude',
            'koreksi_subuh', 'koreksi_syuruq', 'koreksi_dzuhur',
            'koreksi_ashar', 'koreksi_maghrib', 'koreksi_isya',
            'iqomah_subuh', 'iqomah_dzuhur', 'iqomah_ashar',
            'iqomah_maghrib', 'iqomah_isya', 'durasi_sholat_menit',
            'manual_imsak', 'manual_subuh', 'manual_syuruq',
            'manual_dzuhur', 'manual_ashar', 'manual_maghrib', 'manual_isya'
        ];

        $setClauses = [];
        $params = [];
        foreach ($fields as $field) {
            if (array_key_exists($field, $body)) {
                $setClauses[] = "`$field` = :$field";
                $params[$field] = $body[$field];
            }
        }

        if (!empty($setClauses)) {
            $sql = 'UPDATE waktu_sholat_config SET ' . implode(', ', $setClauses) . ' WHERE id = 1';
            $stmt = $pdo->prepare($sql);
            $stmt->execute($params);
        }

        $config = $pdo->query('SELECT * FROM waktu_sholat_config WHERE id = 1 LIMIT 1')->fetch();
        $result = PrayerTimeCalculator::getTodaySchedule($config);
        Response::json($result, 'Pengaturan waktu sholat berhasil disimpan.');
    }
}

