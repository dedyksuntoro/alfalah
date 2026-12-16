<?php
declare(strict_types=1);

require_once __DIR__ . '/core/Response.php';
require_once __DIR__ . '/core/Database.php';

$sqlFile = __DIR__ . '/database/schema.sql';
if (!file_exists($sqlFile)) {
    fwrite(STDERR, "File schema.sql tidak ditemukan.\n");
    exit(1);
}

$pdo = Database::getConnection();
$sql = file_get_contents($sqlFile);

$pdo->exec($sql);
$pdo->exec("UPDATE masjid_profile SET nama_masjid = 'Masjid Al-Falah' WHERE id = 1");
$pdo->exec("UPDATE tv_config SET running_text = REPLACE(running_text, 'Masjid Jami'' Al-Falah', 'Masjid Al-Falah') WHERE id = 1");

$tables = $pdo->query('SHOW TABLES')->fetchAll(PDO::FETCH_COLUMN);
echo "✅ Migrasi & Seed Database masjidal_dbase Berhasil!\n";
echo "Daftar Tabel (" . count($tables) . "): " . implode(', ', $tables) . "\n";

