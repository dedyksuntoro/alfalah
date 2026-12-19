<?php
declare(strict_types=1);

class Database
{
    private static ?PDO $instance = null;

    public static function getConnection(): PDO
    {
        if (self::$instance !== null) {
            return self::$instance;
        }

        $config = require __DIR__ . '/../config/config.php';
        $db = $config['db'];

        $options = [
            PDO::ATTR_ERRMODE            => PDO::ERRMODE_EXCEPTION,
            PDO::ATTR_DEFAULT_FETCH_MODE => PDO::FETCH_ASSOC,
            PDO::ATTR_EMULATE_PREPARES   => true, // mendukung multi-statement saat migrasi
        ];

        $hosts = [$db['host'], 'localhost'];
        $passwords = array_unique([$db['password'], 'namadepanmu', 'nnamadepanmu', '']);
        $lastError = null;

        foreach ($hosts as $host) {
            foreach ($passwords as $pass) {
                try {
                    $dsn = sprintf(
                        'mysql:host=%s;port=%s;dbname=%s;charset=%s',
                        $host,
                        $db['port'],
                        $db['dbname'],
                        $db['charset']
                    );
                    self::$instance = new PDO($dsn, $db['username'], $pass, $options);
                    self::ensureRbacSchema(self::$instance);
                    return self::$instance;
                } catch (PDOException $e) {
                    $lastError = $e;
                }
            }
        }

        Response::error(
            'Gagal terhubung ke database MySQL: ' . ($lastError ? $lastError->getMessage() : 'Unknown error'),
            500
        );
    }

    private static function ensureRbacSchema(PDO $pdo): void
    {
        try {
            $pdo->exec("ALTER TABLE `users` MODIFY COLUMN `role` VARCHAR(100) NOT NULL DEFAULT 'Takmir Operasional'");

            $cols = $pdo->query("SHOW COLUMNS FROM `users` LIKE 'permissions'")->fetchAll();
            if (empty($cols)) {
                $pdo->exec("ALTER TABLE `users` ADD COLUMN `permissions` TEXT DEFAULT NULL AFTER `role`");

                $allModules = json_encode([
                    'keuangan', 'waktu_sholat', 'kajian', 'acara', 'proyek', 'donasi', 'jamaah', 'laporan', 'tv_remote', 'users'
                ]);
                $bendaharaModules = json_encode([
                    'keuangan', 'proyek', 'donasi', 'laporan'
                ]);

                // Update akun existing
                $stmtAdmin = $pdo->prepare("UPDATE `users` SET `permissions` = :p WHERE `role` = 'admin'");
                $stmtAdmin->execute(['p' => $allModules]);

                $stmtBend = $pdo->prepare("UPDATE `users` SET `permissions` = :p WHERE `role` = 'bendahara'");
                $stmtBend->execute(['p' => $bendaharaModules]);

                // Tambahkan akun Super Admin
                $hash = '$2y$12$1T5uCheKhysuutdPQRezJe7J.eDzxOp8m2Tu2P3KQRP3J9fo9vr6y'; // admin123
                $stmtSuper = $pdo->prepare("
                    INSERT IGNORE INTO `users` (`nama`, `username`, `email`, `password_hash`, `role`, `permissions`, `no_hp`, `is_active`)
                    VALUES ('Super Admin Masjid', 'superadmin', 'superadmin@masjidalfalah.id', :hash, 'super_admin', :perms, '081200000001', 1)
                ");
                $stmtSuper->execute([
                    'hash'  => $hash,
                    'perms' => $allModules,
                ]);
            }

            // Selalu pastikan akun superadmin memiliki hak akses ke semua modul (11 modul)
            try {
                $all11 = json_encode([
                    'keuangan', 'waktu_sholat', 'kajian', 'acara', 'proyek', 'donasi', 'jamaah', 'banner', 'laporan', 'tv_remote', 'users'
                ]);
                $pdo->prepare("UPDATE `users` SET `permissions` = :p WHERE `username` = 'superadmin' OR `role` IN ('super_admin', 'Super Admin')")->execute(['p' => $all11]);
            } catch (Throwable $ignore) {}
            // Pastikan tabel keuangan_pos (Pos Kas / Pos Anggaran) sudah ada
            $posTable = $pdo->query("SHOW TABLES LIKE 'keuangan_pos'")->fetchAll();
            if (empty($posTable)) {
                $pdo->exec("
                    CREATE TABLE IF NOT EXISTS `keuangan_pos` (
                      `id` INT AUTO_INCREMENT PRIMARY KEY,
                      `nama_pos` VARCHAR(150) NOT NULL,
                      `kode_pos` VARCHAR(30) DEFAULT NULL,
                      `keterangan` TEXT,
                      `target_anggaran` DECIMAL(15, 2) NOT NULL DEFAULT 0.00,
                      `is_active` TINYINT(1) NOT NULL DEFAULT 1,
                      `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                      `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
                    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
                ");

                // Seed default Pos Kas
                $pdo->exec("
                    INSERT IGNORE INTO `keuangan_pos` (`id`, `nama_pos`, `kode_pos`, `keterangan`) VALUES
                    (1, 'Kas Operasional & Harian Masjid', 'POS-OPS', 'Untuk operasional rutin harian, tagihan listrik, kebersihan, imam & khotib'),
                    (2, 'Kas Pembangunan & Renovasi', 'POS-BANGUN', 'Khusus wakaf dan renovasi fisik masjid, tempat wudhu, dan sarana'),
                    (3, 'Kas Sosial & Santunan Yatim Dhuafa', 'POS-SOSIAL', 'Dana zakat, infaq yatim, dan bantuan warga dhuafa sekitar masjid'),
                    (4, 'Kas Dakwah & Kajian', 'POS-DAKWAH', 'Operasional kegiatan kajian, tabligh akbar, snack jamaah dan buku');
                ");
            }

            // Pastikan kolom pos_id ada di keuangan_transaksi
            $posCol = $pdo->query("SHOW COLUMNS FROM `keuangan_transaksi` LIKE 'pos_id'")->fetchAll();
            if (empty($posCol)) {
                $pdo->exec("ALTER TABLE `keuangan_transaksi` ADD COLUMN `pos_id` INT DEFAULT 1 AFTER `id`");
                $pdo->exec("UPDATE `keuangan_transaksi` SET `pos_id` = 1 WHERE `pos_id` IS NULL");
                $pdo->exec("ALTER TABLE `keuangan_transaksi` ADD CONSTRAINT `fk_transaksi_pos` FOREIGN KEY (`pos_id`) REFERENCES `keuangan_pos` (`id`) ON DELETE SET NULL");
            }

            // Pastikan profil & koordinat Masjid Al-Falah Gadang Malang terupdate
            $pdo->exec("
                UPDATE `masjid_profile`
                SET `nama_masjid` = 'Masjid Al-Falah',
                    `alamat` = 'Jl. Raya Gadang No.234, Gadang, Kec. Sukun',
                    `kota` = 'Kota Malang',
                    `provinsi` = 'Jawa Timur 65149',
                    `latitude` = -8.0185000,
                    `longitude` = 112.6275000
                WHERE `id` = 1 AND (`kota` = 'Jakarta Selatan' OR `alamat` LIKE '%No. 45%')
            ");
            $pdo->exec("
                UPDATE `waktu_sholat_config`
                SET `latitude` = -8.0185000,
                    `longitude` = 112.6275000
                WHERE `id` = 1 AND `latitude` = -6.2087634
            ");

            // Pastikan kolom tipe di kajian fleksibel (VARCHAR) agar bisa ditambah dinamis oleh pengguna
            try {
                $pdo->exec("ALTER TABLE `kajian` MODIFY COLUMN `tipe` VARCHAR(100) NOT NULL DEFAULT 'rutin'");
            } catch (Throwable $ignore) {}

            // Pastikan tabel kajian_jenis tersedia
            $pdo->exec("
                CREATE TABLE IF NOT EXISTS `kajian_jenis` (
                  `id` INT AUTO_INCREMENT PRIMARY KEY,
                  `nama_jenis` VARCHAR(100) NOT NULL,
                  `deskripsi` VARCHAR(255) DEFAULT NULL,
                  `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
                ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
            ");

            $countJenis = (int) $pdo->query("SELECT COUNT(*) FROM `kajian_jenis`")->fetchColumn();
            if ($countJenis === 0) {
                $pdo->exec("
                    INSERT IGNORE INTO `kajian_jenis` (`nama_jenis`, `deskripsi`) VALUES
                    ('Kajian Rutin', 'Kajian berkala/harian/mingguan untuk jamaah masjid'),
                    ('Tematik', 'Kajian dengan topik khusus atau pembahasan tertentu'),
                    ('Tabligh Akbar', 'Kajian akbar berskala luas, umum, dan undangan massal');
                ");
            }

            // Pastikan kolom pos_id ada di tabel acara (integrasi anggaran ke kas keuangan)
            try {
                $acaraPosCol = $pdo->query("SHOW COLUMNS FROM `acara` LIKE 'pos_id'")->fetchAll();
                if (empty($acaraPosCol)) {
                    $pdo->exec("ALTER TABLE `acara` ADD COLUMN `pos_id` INT DEFAULT 1 AFTER `anggaran`");
                }
            } catch (Throwable $ignore) {}

            // Pastikan kolom acara_id ada di tabel keuangan_transaksi (relasi pengeluaran acara)
            try {
                $transAcaraCol = $pdo->query("SHOW COLUMNS FROM `keuangan_transaksi` LIKE 'acara_id'")->fetchAll();
                if (empty($transAcaraCol)) {
                    $pdo->exec("ALTER TABLE `keuangan_transaksi` ADD COLUMN `acara_id` INT DEFAULT NULL AFTER `proyek_id`");
                }
            } catch (Throwable $ignore) {}

            // Pastikan tabel donasi (Galang Dana Sosial / Kemanusiaan) tersedia
            try {
                $pdo->exec("
                    CREATE TABLE IF NOT EXISTS `donasi` (
                      `id` INT AUTO_INCREMENT PRIMARY KEY,
                      `judul` VARCHAR(200) NOT NULL,
                      `kategori` VARCHAR(60) NOT NULL DEFAULT 'kesehatan',
                      `penerima_manfaat` VARCHAR(150) NOT NULL,
                      `penanggung_jawab` VARCHAR(150) DEFAULT NULL,
                      `target_dana` DECIMAL(15, 2) NOT NULL DEFAULT 0.00,
                      `dana_terkumpul` DECIMAL(15, 2) NOT NULL DEFAULT 0.00,
                      `dana_tersalurkan` DECIMAL(15, 2) NOT NULL DEFAULT 0.00,
                      `pos_id` INT DEFAULT 3,
                      `tanggal_mulai` DATE NOT NULL,
                      `batas_waktu` DATE DEFAULT NULL,
                      `cerita` TEXT DEFAULT NULL,
                      `status` VARCHAR(40) NOT NULL DEFAULT 'aktif',
                      `tampil_di_tv` TINYINT(1) NOT NULL DEFAULT 1,
                      `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                      `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
                    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
                ");

                $transDonasiCol = $pdo->query("SHOW COLUMNS FROM `keuangan_transaksi` LIKE 'donasi_id'")->fetchAll();
                if (empty($transDonasiCol)) {
                    $pdo->exec("ALTER TABLE `keuangan_transaksi` ADD COLUMN `donasi_id` INT DEFAULT NULL AFTER `acara_id`");

                    // Tambahkan akses modul donasi secara otomatis pada peran sistem yang sudah ada
                    $roleRows = $pdo->query("SELECT id, permissions FROM `roles`")->fetchAll();
                    foreach ($roleRows as $rr) {
                        $perms = json_decode((string) ($rr['permissions'] ?? '[]'), true);
                        if (is_array($perms) && !in_array('donasi', $perms, true) && !in_array('donasi:read', $perms, true)) {
                            $perms[] = 'donasi';
                            $updR = $pdo->prepare("UPDATE `roles` SET `permissions` = :p WHERE `id` = :id");
                            $updR->execute(['p' => json_encode(array_values(array_unique($perms))), 'id' => $rr['id']]);
                        }
                    }
                }

                // Pastikan kolom jamaah_id ada di tabel donasi (relasi penerima manfaat dari data jamaah)
                $donasiJamaahCol = $pdo->query("SHOW COLUMNS FROM `donasi` LIKE 'jamaah_id'")->fetchAll();
                if (empty($donasiJamaahCol)) {
                    $pdo->exec("ALTER TABLE `donasi` ADD COLUMN `jamaah_id` INT DEFAULT NULL AFTER `penerima_manfaat`");
                }

                // Pastikan kolom bank_nama, bank_nomor, bank_atas_nama, qris_data ada di tabel masjid_profile
                $bankNamaCol = $pdo->query("SHOW COLUMNS FROM `masjid_profile` LIKE 'bank_nama'")->fetchAll();
                if (empty($bankNamaCol)) {
                    $pdo->exec("
                        ALTER TABLE `masjid_profile`
                        ADD COLUMN `bank_nama` VARCHAR(100) DEFAULT 'BSI' AFTER `rekening_infaq`,
                        ADD COLUMN `bank_nomor` VARCHAR(100) DEFAULT '7123456789' AFTER `bank_nama`,
                        ADD COLUMN `bank_atas_nama` VARCHAR(150) DEFAULT 'DKM Masjid Al-Falah' AFTER `bank_nomor`
                    ");
                }
                $qrisDataCol = $pdo->query("SHOW COLUMNS FROM `masjid_profile` LIKE 'qris_data'")->fetchAll();
                if (empty($qrisDataCol)) {
                    $pdo->exec("
                        ALTER TABLE `masjid_profile`
                        ADD COLUMN `qris_mime` VARCHAR(50) DEFAULT 'image/png' AFTER `qris_url`,
                        ADD COLUMN `qris_data` LONGTEXT DEFAULT NULL AFTER `qris_mime`
                    ");
                }
            } catch (Throwable $ignore) {}
            // Pastikan kolom pos_id ada di tabel proyek (integrasi kas penampung proyek)
            try {
                $proyekPosCol = $pdo->query("SHOW COLUMNS FROM `proyek` LIKE 'pos_id'")->fetchAll();
                if (empty($proyekPosCol)) {
                    $pdo->exec("ALTER TABLE `proyek` ADD COLUMN `pos_id` INT DEFAULT 2 AFTER `dana_terkumpul`");
                }
            } catch (Throwable $ignore) {}

            // Pastikan tabel master asnaf, jamaah, dan jamaah_anak tersedia
            try {
                $pdo->exec("
                    CREATE TABLE IF NOT EXISTS `jamaah_asnaf` (
                        `id` INT AUTO_INCREMENT PRIMARY KEY,
                        `nama_asnaf` VARCHAR(100) NOT NULL,
                        `keterangan` VARCHAR(255) DEFAULT NULL,
                        `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
                    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
                ");

                $countAsnaf = (int) $pdo->query("SELECT COUNT(*) FROM `jamaah_asnaf`")->fetchColumn();
                if ($countAsnaf === 0) {
                    $pdo->exec("
                        INSERT IGNORE INTO `jamaah_asnaf` (`nama_asnaf`, `keterangan`) VALUES
                        ('Fakir', 'Tidak memiliki harta atau penghasilan mencukupi kebutuhan pokok minimum'),
                        ('Miskin', 'Memiliki penghasilan namun tidak mencukupi kebutuhan dasar sehari-hari'),
                        ('Fisabilillah', 'Pejuang di jalan Allah / dakwah kebaikan umat Islam'),
                        ('Ibnu Sabil', 'Musafir yang kehabisan bekal dalam perjalanan ketaatan'),
                        ('Gharimin', 'Orang yang terlilit hutang mendesak demi kebutuhan pokok');
                    ");
                }

                $pdo->exec("
                    CREATE TABLE IF NOT EXISTS `jamaah` (
                        `id` INT AUTO_INCREMENT PRIMARY KEY,
                        `nama` VARCHAR(150) NOT NULL,
                        `no_hp` VARCHAR(30) NOT NULL,
                        `alamat` TEXT NOT NULL,
                        `tanggal_lahir` DATE DEFAULT NULL,
                        `pekerjaan` VARCHAR(100) DEFAULT NULL,
                        `keahlian` VARCHAR(150) DEFAULT NULL,
                        `status` VARCHAR(50) NOT NULL DEFAULT 'jamaah',
                        -- Data Khusus Mustahik
                        `kategori_asnaf` VARCHAR(100) DEFAULT NULL,
                        `penghasilan_min` DECIMAL(15, 2) DEFAULT 0.00,
                        `penghasilan_max` DECIMAL(15, 2) DEFAULT 0.00,
                        `jumlah_tanggungan` INT DEFAULT 0,
                        `bantuan_pemerintah` VARCHAR(255) DEFAULT NULL,
                        `kondisi_khusus` TEXT DEFAULT NULL,
                        -- Data Khusus Yatim / Dhuafa
                        `status_orang_tua` VARCHAR(100) DEFAULT NULL,
                        `pendidikan` VARCHAR(100) DEFAULT NULL,
                        `kebutuhan_utama` TEXT DEFAULT NULL,
                        `catatan` TEXT DEFAULT NULL,
                        `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                        `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
                    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
                ");

                $pdo->exec("
                    CREATE TABLE IF NOT EXISTS `jamaah_anak` (
                        `id` INT AUTO_INCREMENT PRIMARY KEY,
                        `jamaah_id` INT NOT NULL,
                        `nama_anak` VARCHAR(150) NOT NULL,
                        `tanggal_lahir` DATE DEFAULT NULL,
                        `umur` INT DEFAULT NULL,
                        `nama_sekolah` VARCHAR(150) DEFAULT NULL,
                        `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                        CONSTRAINT `fk_anak_jamaah` FOREIGN KEY (`jamaah_id`) REFERENCES `jamaah` (`id`) ON DELETE CASCADE
                    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
                ");

                // Pastikan izin roles dikelola oleh admin/superadmin via UI Manajemen Pengguna
            } catch (Throwable $ignore) {}

            // Pastikan tabel tv_devices untuk sistem pairing 6-digit TV Masjid tersedia
            try {
                $pdo->exec("
                    CREATE TABLE IF NOT EXISTS `tv_devices` (
                        `id` INT AUTO_INCREMENT PRIMARY KEY,
                        `device_name` VARCHAR(150) NOT NULL DEFAULT 'Smart TV Masjid',
                        `pairing_code` VARCHAR(10) NOT NULL UNIQUE,
                        `device_token` VARCHAR(64) DEFAULT NULL UNIQUE,
                        `is_paired` TINYINT(1) NOT NULL DEFAULT 0,
                        `paired_by` INT DEFAULT NULL,
                        `paired_at` DATETIME DEFAULT NULL,
                        `last_ping` DATETIME DEFAULT NULL,
                        `ip_address` VARCHAR(50) DEFAULT NULL,
                        `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                        `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
                        INDEX `idx_pairing_code` (`pairing_code`),
                        INDEX `idx_device_token` (`device_token`)
                    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
                ");
            } catch (Throwable $ignore) {}

            // Pastikan tabel banners (Gambar / Banner Informasi TV) dan kolom tv_config terkait tersedia
            try {
                $pdo->exec("
                    CREATE TABLE IF NOT EXISTS `banners` (
                        `id` INT AUTO_INCREMENT PRIMARY KEY,
                        `judul` VARCHAR(150) NOT NULL,
                        `deskripsi` VARCHAR(255) DEFAULT NULL,
                        `ukuran` VARCHAR(50) NOT NULL DEFAULT '1280x720 (16:9)',
                        `lebar` INT NOT NULL DEFAULT 1280,
                        `tinggi` INT NOT NULL DEFAULT 720,
                        `mime_type` VARCHAR(50) NOT NULL DEFAULT 'image/png',
                        `image_data` LONGTEXT NOT NULL,
                        `tampilkan_teks` TINYINT(1) NOT NULL DEFAULT 1,
                        `urutan` INT NOT NULL DEFAULT 0,
                        `tampil_di_tv` TINYINT(1) NOT NULL DEFAULT 1,
                        `status` VARCHAR(30) NOT NULL DEFAULT 'aktif',
                        `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
                        `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
                    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
                ");

                $showDonasiCol = $pdo->query("SHOW COLUMNS FROM `tv_config` LIKE 'show_donasi'")->fetchAll();
                if (empty($showDonasiCol)) {
                    $pdo->exec("ALTER TABLE `tv_config` ADD COLUMN `show_donasi` TINYINT(1) NOT NULL DEFAULT 1 AFTER `show_proyek`");
                }

                $showBannerCol = $pdo->query("SHOW COLUMNS FROM `tv_config` LIKE 'show_banner'")->fetchAll();
                if (empty($showBannerCol)) {
                    $pdo->exec("ALTER TABLE `tv_config` ADD COLUMN `show_banner` TINYINT(1) NOT NULL DEFAULT 1 AFTER `show_donasi`");
                }

                $volTvCol = $pdo->query("SHOW COLUMNS FROM `tv_config` LIKE 'volume_tv'")->fetchAll();
                if (empty($volTvCol)) {
                    $pdo->exec("ALTER TABLE `tv_config` ADD COLUMN `volume_tv` INT NOT NULL DEFAULT 80 AFTER `durasi_slide_detik`");
                }

                $pdo->exec("
                    ALTER TABLE `tv_config`
                    MODIFY COLUMN `mode_tampilan` ENUM(
                        'auto_slide','fokus_sholat','fokus_keuangan','fokus_kajian',
                        'fokus_acara','fokus_proyek','fokus_donasi','fokus_banner','pengumuman_penuh'
                    ) NOT NULL DEFAULT 'auto_slide'
                ");

                foreach (['kajian', 'acara', 'proyek', 'donasi'] as $imgTbl) {
                    $col = $pdo->query("SHOW COLUMNS FROM `$imgTbl` LIKE 'image_data'")->fetchAll();
                    if (empty($col)) {
                        $pdo->exec("ALTER TABLE `$imgTbl` ADD COLUMN `image_mime` VARCHAR(50) NULL, ADD COLUMN `image_data` LONGTEXT NULL");
                    }
                }
            } catch (Throwable $ignore) {}
        } catch (Throwable $e) {
            // Abaikan jika tabel belum dibuat saat proses migrasi awal
        }
    }
}
