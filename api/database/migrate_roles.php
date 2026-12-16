<?php
declare(strict_types=1);

require_once __DIR__ . '/../core/Response.php';
require_once __DIR__ . '/../core/Database.php';

try {
    $pdo = Database::getConnection();

    // 1. Buat tabel roles jika belum ada
    $pdo->exec("
        CREATE TABLE IF NOT EXISTS `roles` (
            `id` INT AUTO_INCREMENT PRIMARY KEY,
            `nama_role` VARCHAR(100) NOT NULL,
            `deskripsi` VARCHAR(255) DEFAULT NULL,
            `permissions` TEXT DEFAULT NULL,
            `is_system` TINYINT(1) NOT NULL DEFAULT 0,
            `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
    ");

    // 2. Tambahkan kolom role_id pada users jika belum ada
    $cols = $pdo->query("SHOW COLUMNS FROM `users` LIKE 'role_id'")->fetchAll();
    if (empty($cols)) {
        $pdo->exec("ALTER TABLE `users` ADD COLUMN `role_id` INT NULL AFTER `role`");
    }

    // 3. Tambahkan default roles jika tabel masih kosong
    $roleCount = (int) $pdo->query("SELECT COUNT(*) FROM `roles`")->fetchColumn();
    if ($roleCount === 0) {
        $defaultRoles = [
            [
                'id' => 1,
                'nama' => 'Super Admin',
                'deskripsi' => 'Akses penuh tanpa batas ke seluruh modul sistem & manajemen akun',
                'perms' => ['keuangan', 'waktu_sholat', 'kajian', 'acara', 'proyek', 'laporan', 'tv_remote', 'users'],
                'is_system' => 1,
            ],
            [
                'id' => 2,
                'nama' => 'Ketua DKM',
                'deskripsi' => 'Pengurus inti, mengelola seluruh kegiatan, kas, dan laporan masjid',
                'perms' => ['keuangan', 'waktu_sholat', 'kajian', 'acara', 'proyek', 'laporan', 'tv_remote'],
                'is_system' => 0,
            ],
            [
                'id' => 3,
                'nama' => 'Bendahara',
                'deskripsi' => 'Mengelola keuangan kas masjid, proyek infaq/wakaf, dan laporan kas',
                'perms' => ['keuangan', 'proyek', 'laporan'],
                'is_system' => 0,
            ],
            [
                'id' => 4,
                'nama' => 'Seksi Dakwah & Kajian',
                'deskripsi' => 'Mengatur jadwal kajian rutin, pemateri, dan agenda acara masjid',
                'perms' => ['kajian', 'acara', 'waktu_sholat:read'],
                'is_system' => 0,
            ],
            [
                'id' => 5,
                'nama' => 'Takmir Operasional',
                'deskripsi' => 'Operasional masjid dengan akses lihat (read-only)',
                'perms' => ['keuangan:read', 'proyek:read', 'kajian:read', 'acara:read', 'waktu_sholat:read', 'tv_remote:read', 'laporan:read'],
                'is_system' => 0,
            ],
        ];

        $ins = $pdo->prepare("INSERT INTO `roles` (`id`, `nama_role`, `deskripsi`, `permissions`, `is_system`) VALUES (:id, :nama, :deskripsi, :perms, :is_system)");
        foreach ($defaultRoles as $r) {
            $ins->execute([
                'id' => $r['id'],
                'nama' => $r['nama'],
                'deskripsi' => $r['deskripsi'],
                'perms' => json_encode($r['perms']),
                'is_system' => $r['is_system'],
            ]);
        }
    }

    // 4. Sinkronkan users yang ada ke role_id yang sesuai
    $pdo->exec("UPDATE `users` SET `role_id` = 1, `role` = 'Super Admin' WHERE `role` = 'super_admin' OR `username` = 'superadmin'");
    $pdo->exec("UPDATE `users` SET `role_id` = 2, `role` = 'Ketua DKM' WHERE (`role` = 'admin' OR `username` = 'admin') AND `role_id` IS NULL");
    $pdo->exec("UPDATE `users` SET `role_id` = 3, `role` = 'Bendahara' WHERE (`role` = 'bendahara' OR `username` = 'bendahara') AND `role_id` IS NULL");
    $pdo->exec("UPDATE `users` SET `role_id` = 5, `role` = 'Takmir Operasional' WHERE `role_id` IS NULL");

    echo "✅ Migrasi tabel roles & pembaruan role_id users berhasil!\n";
} catch (\Throwable $e) {
    echo "❌ Error migrasi: " . $e->getMessage() . "\n";
    exit(1);
}

