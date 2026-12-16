-- ============================================================================
-- Skema Database: masjidal_dbase (Sistem Informasi & Smart TV Masjid Al-Falah)
-- ============================================================================

CREATE DATABASE IF NOT EXISTS `masjidal_dbase`
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE `masjidal_dbase`;

-- 1. Tabel Users (Admin, Bendahara, Takmir, Jamaah)
CREATE TABLE IF NOT EXISTS `users` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `nama` VARCHAR(100) NOT NULL,
  `username` VARCHAR(50) NOT NULL UNIQUE,
  `email` VARCHAR(100) DEFAULT NULL UNIQUE,
  `password_hash` VARCHAR(255) NOT NULL,
  `role` ENUM('admin', 'bendahara', 'takmir', 'jamaah') NOT NULL DEFAULT 'takmir',
  `no_hp` VARCHAR(25) DEFAULT NULL,
  `is_active` TINYINT(1) NOT NULL DEFAULT 1,
  `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2. Tabel Profil Masjid
CREATE TABLE IF NOT EXISTS `masjid_profile` (
  `id` INT PRIMARY KEY DEFAULT 1,
  `nama_masjid` VARCHAR(150) NOT NULL DEFAULT 'Masjid Al-Falah',
  `alamat` TEXT,
  `kota` VARCHAR(100) DEFAULT 'Kota Malang',
  `provinsi` VARCHAR(100) DEFAULT 'Jawa Timur 65149',
  `latitude` DECIMAL(10, 7) NOT NULL DEFAULT -8.0185000,
  `longitude` DECIMAL(10, 7) NOT NULL DEFAULT 112.6275000,
  `timezone` VARCHAR(50) NOT NULL DEFAULT 'Asia/Jakarta',
  `rekening_infaq` VARCHAR(255) DEFAULT 'BSI 7123456789 a.n. DKM Masjid Al-Falah',
  `qris_url` VARCHAR(255) DEFAULT NULL,
  `kontak_wa` VARCHAR(30) DEFAULT '0812-3456-7890',
  `logo_url` VARCHAR(255) DEFAULT NULL,
  `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. Tabel Konfigurasi Waktu Sholat (Otomatis Hisab / Manual)
CREATE TABLE IF NOT EXISTS `waktu_sholat_config` (
  `id` INT PRIMARY KEY DEFAULT 1,
  `mode` ENUM('otomatis', 'manual') NOT NULL DEFAULT 'otomatis',
  `metode_hisab` VARCHAR(50) NOT NULL DEFAULT 'kemenag',
  `latitude` DECIMAL(10, 7) NOT NULL DEFAULT -8.0185000,
  `longitude` DECIMAL(10, 7) NOT NULL DEFAULT 112.6275000,
  -- Koreksi menit (+/-) untuk mode otomatis
  `koreksi_subuh` INT NOT NULL DEFAULT 0,
  `koreksi_syuruq` INT NOT NULL DEFAULT 0,
  `koreksi_dzuhur` INT NOT NULL DEFAULT 0,
  `koreksi_ashar` INT NOT NULL DEFAULT 0,
  `koreksi_maghrib` INT NOT NULL DEFAULT 0,
  `koreksi_isya` INT NOT NULL DEFAULT 0,
  -- Jeda Iqomah (menit) untuk hitung mundur di TV
  `iqomah_subuh` INT NOT NULL DEFAULT 12,
  `iqomah_dzuhur` INT NOT NULL DEFAULT 10,
  `iqomah_ashar` INT NOT NULL DEFAULT 10,
  `iqomah_maghrib` INT NOT NULL DEFAULT 7,
  `iqomah_isya` INT NOT NULL DEFAULT 10,
  `durasi_sholat_menit` INT NOT NULL DEFAULT 10,
  -- Jam Manual (HH:MM) jika mode = 'manual'
  `manual_imsak` VARCHAR(5) NOT NULL DEFAULT '04:25',
  `manual_subuh` VARCHAR(5) NOT NULL DEFAULT '04:35',
  `manual_syuruq` VARCHAR(5) NOT NULL DEFAULT '05:50',
  `manual_dzuhur` VARCHAR(5) NOT NULL DEFAULT '11:55',
  `manual_ashar` VARCHAR(5) NOT NULL DEFAULT '15:15',
  `manual_maghrib` VARCHAR(5) NOT NULL DEFAULT '17:58',
  `manual_isya` VARCHAR(5) NOT NULL DEFAULT '19:10',
  `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 4. Tabel Pos Kas / Pos Anggaran (Induk Transaksi Keuangan)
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

-- 5. Tabel Kategori Keuangan
CREATE TABLE IF NOT EXISTS `keuangan_kategori` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `nama_kategori` VARCHAR(100) NOT NULL,
  `tipe` ENUM('pemasukan', 'pengeluaran') NOT NULL,
  `keterangan` VARCHAR(255) DEFAULT NULL,
  `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 6. Tabel Transaksi Keuangan (Anak Transaksi)
CREATE TABLE IF NOT EXISTS `keuangan_transaksi` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `pos_id` INT DEFAULT NULL,
  `kategori_id` INT DEFAULT NULL,
  `proyek_id` INT DEFAULT NULL,
  `tipe` ENUM('pemasukan', 'pengeluaran') NOT NULL,
  `judul` VARCHAR(150) NOT NULL,
  `nominal` DECIMAL(15, 2) NOT NULL DEFAULT 0.00,
  `tanggal` DATE NOT NULL,
  `metode_pembayaran` ENUM('tunai', 'transfer', 'qris') NOT NULL DEFAULT 'tunai',
  `donatur_atau_penerima` VARCHAR(100) DEFAULT NULL,
  `keterangan` TEXT,
  `bukti_url` VARCHAR(255) DEFAULT NULL,
  `created_by` INT DEFAULT NULL,
  `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  CONSTRAINT `fk_transaksi_pos` FOREIGN KEY (`pos_id`) REFERENCES `keuangan_pos` (`id`) ON DELETE SET NULL,
  CONSTRAINT `fk_transaksi_kategori` FOREIGN KEY (`kategori_id`) REFERENCES `keuangan_kategori` (`id`) ON DELETE SET NULL,
  CONSTRAINT `fk_transaksi_proyek` FOREIGN KEY (`proyek_id`) REFERENCES `proyek` (`id`) ON DELETE SET NULL,
  CONSTRAINT `fk_transaksi_user` FOREIGN KEY (`created_by`) REFERENCES `users` (`id`) ON DELETE SET NULL,
  INDEX `idx_tanggal` (`tanggal`),
  INDEX `idx_tipe` (`tipe`),
  INDEX `idx_proyek` (`proyek_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 6. Tabel Kajian
CREATE TABLE IF NOT EXISTS `kajian_jenis` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `nama_jenis` VARCHAR(100) NOT NULL,
  `deskripsi` VARCHAR(255) DEFAULT NULL,
  `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `kajian` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `judul` VARCHAR(150) NOT NULL,
  `pemateri` VARCHAR(120) NOT NULL,
  `kitab_atau_tema` VARCHAR(150) DEFAULT NULL,
  `tipe` VARCHAR(100) NOT NULL DEFAULT 'rutin',
  `hari_rutin` VARCHAR(50) DEFAULT NULL,
  `tanggal` DATE NOT NULL,
  `waktu_mulai` VARCHAR(20) NOT NULL DEFAULT 'Ba''da Maghrib',
  `waktu_selesai` VARCHAR(20) DEFAULT 'Isya',
  `lokasi` VARCHAR(100) NOT NULL DEFAULT 'Ruang Utama Masjid Al-Falah',
  `deskripsi` TEXT,
  `poster_url` VARCHAR(255) DEFAULT NULL,
  `tampil_di_tv` TINYINT(1) NOT NULL DEFAULT 1,
  `status` ENUM('aktif', 'selesai', 'batal') NOT NULL DEFAULT 'aktif',
  `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 7. Tabel Acara / Kegiatan Masjid
CREATE TABLE IF NOT EXISTS `acara` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `nama_acara` VARCHAR(150) NOT NULL,
  `kategori` ENUM('phbi', 'sosial', 'ramadhan', 'qurban', 'pemuda', 'lainnya') NOT NULL DEFAULT 'sosial',
  `tanggal_mulai` DATE NOT NULL,
  `tanggal_selesai` DATE DEFAULT NULL,
  `waktu` VARCHAR(50) NOT NULL DEFAULT '08:00 WIB - Selesai',
  `lokasi` VARCHAR(120) NOT NULL DEFAULT ' Kompleks Masjid Al-Falah',
  `penanggung_jawab` VARCHAR(100) DEFAULT NULL,
  `anggaran` DECIMAL(15, 2) NOT NULL DEFAULT 0.00,
  `deskripsi` TEXT,
  `poster_url` VARCHAR(255) DEFAULT NULL,
  `tampil_di_tv` TINYINT(1) NOT NULL DEFAULT 1,
  `status` ENUM('akan_datang', 'berlangsung', 'selesai') NOT NULL DEFAULT 'akan_datang',
  `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 8. Tabel Proyek Pembangunan & Inventaris Masjid
CREATE TABLE IF NOT EXISTS `proyek` (
  `id` INT AUTO_INCREMENT PRIMARY KEY,
  `nama_proyek` VARCHAR(150) NOT NULL,
  `deskripsi` TEXT,
  `target_dana` DECIMAL(15, 2) NOT NULL DEFAULT 0.00,
  `dana_terkumpul` DECIMAL(15, 2) NOT NULL DEFAULT 0.00,
  `persentase_fisik` INT NOT NULL DEFAULT 0,
  `tanggal_mulai` DATE DEFAULT NULL,
  `target_selesai` DATE DEFAULT NULL,
  `penanggung_jawab` VARCHAR(100) DEFAULT NULL,
  `foto_url` VARCHAR(255) DEFAULT NULL,
  `tampil_di_tv` TINYINT(1) NOT NULL DEFAULT 1,
  `status` ENUM('perencanaan', 'pengerjaan', 'berjalan', 'selesai', 'tertunda') NOT NULL DEFAULT 'pengerjaan',
  `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 9. Tabel Konfigurasi & Remote Control TV Masjid
CREATE TABLE IF NOT EXISTS `tv_config` (
  `id` INT PRIMARY KEY DEFAULT 1,
  `nama_tv` VARCHAR(100) NOT NULL DEFAULT 'TV Utama Ruang Sholat',
  `mode_tampilan` ENUM('auto_slide', 'fokus_sholat', 'fokus_keuangan', 'fokus_kajian', 'fokus_acara', 'fokus_proyek', 'pengumuman_penuh') NOT NULL DEFAULT 'auto_slide',
  `slide_index_aktif` INT NOT NULL DEFAULT 0,
  `durasi_slide_detik` INT NOT NULL DEFAULT 12,
  `running_text` TEXT NOT NULL,
  `pengumuman_judul` VARCHAR(150) DEFAULT 'Mohon Luruskan dan Rapatkan Shaf',
  `pengumuman_isi` TEXT,
  -- Toggle modul yang ikut ditampilkan di Auto-Slide TV
  `show_keuangan` TINYINT(1) NOT NULL DEFAULT 1,
  `show_kajian` TINYINT(1) NOT NULL DEFAULT 1,
  `show_acara` TINYINT(1) NOT NULL DEFAULT 1,
  `show_proyek` TINYINT(1) NOT NULL DEFAULT 1,
  -- Remote Instant Action (untuk trigger langsung dari HP ke TV)
  `remote_command` VARCHAR(50) DEFAULT 'none',
  `remote_payload` VARCHAR(255) DEFAULT NULL,
  `command_counter` INT NOT NULL DEFAULT 1,
  `last_tv_ping` DATETIME DEFAULT NULL,
  `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================================
-- SEED DATA AWAL (MASJID AL-FALAH)
-- ============================================================================

-- Password default: "admin123" (di-hash dengan password_hash BCRYPT)
INSERT IGNORE INTO `users` (`id`, `nama`, `username`, `email`, `password_hash`, `role`, `no_hp`) VALUES
(1, 'Ketua DKM Al-Falah', 'admin', 'admin@masjidalfalah.id', '$2y$12$1T5uCheKhysuutdPQRezJe7J.eDzxOp8m2Tu2P3KQRP3J9fo9vr6y', 'admin', '081234567890'),
(2, 'Bendahara Masjid', 'bendahara', 'bendahara@masjidalfalah.id', '$2y$12$1T5uCheKhysuutdPQRezJe7J.eDzxOp8m2Tu2P3KQRP3J9fo9vr6y', 'bendahara', '081298765432');

INSERT IGNORE INTO `masjid_profile` (`id`, `nama_masjid`, `alamat`, `kota`, `provinsi`, `latitude`, `longitude`, `timezone`, `rekening_infaq`, `kontak_wa`) VALUES
(1, 'Masjid Al-Falah', 'Jl. Raya Gadang No.234, Gadang, Kec. Sukun', 'Kota Malang', 'Jawa Timur 65149', -8.0185000, 112.6275000, 'Asia/Jakarta', 'BSI 7123456789 a.n. DKM Masjid Al-Falah', '0812-3456-7890');

INSERT IGNORE INTO `waktu_sholat_config` (`id`, `mode`, `metode_hisab`, `latitude`, `longitude`, `iqomah_subuh`, `iqomah_dzuhur`, `iqomah_ashar`, `iqomah_maghrib`, `iqomah_isya`) VALUES
(1, 'otomatis', 'kemenag', -8.0185000, 112.6275000, 12, 10, 10, 7, 10);

INSERT IGNORE INTO `keuangan_kategori` (`id`, `nama_kategori`, `tipe`, `keterangan`) VALUES
(1, 'Infaq Kotak Jumat', 'pemasukan', 'Penerimaan kotak amal sholat Jumat'),
(2, 'Infaq Harian & QRIS', 'pemasukan', 'Infaq rutin jamaah dan transfer QRIS'),
(3, 'Wakaf Pembangunan', 'pemasukan', 'Donasi khusus proyek pembangunan masjid'),
(4, 'Operasional & Listrik', 'pengeluaran', 'Tagihan listrik, air, internet, dan kebersihan'),
(5, 'Bisyaroh Imam & Khotib', 'pengeluaran', 'Honorarium imam, muadzin, dan pemateri kajian'),
(6, 'Konsumsi Kajian & Jumat Berkah', 'pengeluaran', 'Biaya konsumsi jamaah dan kegiatan sosial');

INSERT IGNORE INTO `keuangan_transaksi` (`id`, `kategori_id`, `tipe`, `judul`, `nominal`, `tanggal`, `metode_pembayaran`, `donatur_atau_penerima`, `keterangan`, `created_by`) VALUES
(1, 1, 'pemasukan', 'Infaq Sholat Jumat Pekan 1', 8450000.00, CURDATE() - INTERVAL 10 DAY, 'tunai', 'Jamaah Jumat', 'Kotak amal utama dan teras', 1),
(2, 2, 'pemasukan', 'Infaq QRIS & Transfer Pekan Ini', 3250000.00, CURDATE() - INTERVAL 7 DAY, 'qris', 'Hamba Allah', 'Rekap mutasi QRIS BSI', 2),
(3, 3, 'pemasukan', 'Wakaf Renovasi Tempat Wudhu', 15000000.00, CURDATE() - INTERVAL 5 DAY, 'transfer', 'Bpk. H. Ahmad Sulaiman', 'Transfer via BSI', 2),
(4, 4, 'pengeluaran', 'Tagihan Listrik PLN & PDAM Bulan Ini', 2150000.00, CURDATE() - INTERVAL 4 DAY, 'transfer', 'PLN & PDAM', 'Pembayaran rutin bulanan', 2),
(5, 5, 'pengeluaran', 'Bisyaroh Khotib Jumat & Pemateri Kajian', 1500000.00, CURDATE() - INTERVAL 3 DAY, 'tunai', 'Ustadz & Khotib', 'Honorarium pekan 1-2', 2),
(6, 6, 'pengeluaran', 'Nasi Box Jumat Berkah (150 Pax)', 2250000.00, CURDATE() - INTERVAL 1 DAY, 'tunai', 'Dapur Ummahat Al-Falah', 'Pembagian bada sholat Jumat', 1);

INSERT IGNORE INTO `kajian` (`id`, `judul`, `pemateri`, `kitab_atau_tema`, `tipe`, `hari_rutin`, `tanggal`, `waktu_mulai`, `waktu_selesai`, `lokasi`, `deskripsi`, `tampil_di_tv`, `status`) VALUES
(1, 'Kajian Tafsir Al-Qur''an: Surah Al-Kahfi', 'Ustadz Dr. H. Adi Hidayat, Lc., M.A.', 'Tafsir Ibnu Katsir', 'rutin', 'Setiap Malam Sabtu', CURDATE() + INTERVAL 2 DAY, 'Ba''da Maghrib', 'Isya', 'Ruang Utama Masjid Al-Falah', 'Membahas kandungan dan hikmah Surah Al-Kahfi untuk benteng akhir zaman.', 1, 'aktif'),
(2, 'Fiqih Muamalah & Keuangan Keluarga Muslim', 'Ustadz Dr. Erwandi Tarmizi, M.A.', 'Harta Haram Muamalat Kontemporer', 'tematik', 'Ahad Pagi', CURDATE() + INTERVAL 4 DAY, 'Ba''da Subuh', '06:30 WIB', 'Ruang Utama Masjid Al-Falah', 'Tanya jawab seputar transaksi digital, KPR syariah, dan tabungan.', 1, 'aktif'),
(3, 'Kajian Adab & Tazkiyatun Nafs', 'Ustadz Salim A. Fillah', 'Minhajul Qashidin', 'tabligh_akbar', 'Ahad Pekan Depan', CURDATE() + INTERVAL 9 DAY, '09:00 WIB', '11:30 WIB', 'Ruang Utama & Plaza Masjid', 'Terbuka untuk umum (Ikhwan & Akhwat). Disediakan snack pagi.', 1, 'aktif');

INSERT IGNORE INTO `acara` (`id`, `nama_acara`, `kategori`, `tanggal_mulai`, `tanggal_selesai`, `waktu`, `lokasi`, `penanggung_jawab`, `anggaran`, `deskripsi`, `tampil_di_tv`, `status`) VALUES
(1, 'Santunan Yatim & Dhuafa Bulanan', 'sosial', CURDATE() + INTERVAL 5 DAY, CURDATE() + INTERVAL 5 DAY, '08:30 - 11:30 WIB', 'Aula Serbaguna Masjid Al-Falah', 'Bidang Sosial DKM (Bpk. Ridwan)', 12500000.00, 'Penyaluran santunan pendidikan dan paket sembako untuk 50 anak yatim & lansia warga sekitar.', 1, 'akan_datang'),
(2, 'Pemeriksaan Kesehatan & Donor Darah Gratis', 'sosial', CURDATE() + INTERVAL 12 DAY, CURDATE() + INTERVAL 12 DAY, '08:00 - 13:00 WIB', 'Selasar Timur Masjid Al-Falah', 'Remaja Masjid (RISMA) & PMI', 3500000.00, 'Bekerjasama dengan PMI dan tim medis RS Islam. Cek gula darah, asam urat, dan kolesterol gratis.', 1, 'akan_datang');

INSERT IGNORE INTO `proyek` (`id`, `nama_proyek`, `deskripsi`, `target_dana`, `dana_terkumpul`, `persentase_fisik`, `tanggal_mulai`, `target_selesai`, `penanggung_jawab`, `tampil_di_tv`, `status`) VALUES
(1, 'Renovasi Tempat Wudhu & Toilet Ramah Lansia', 'Peremajaan keramik anti-slip, penambahan 20 titik keran hemat air, dan pembuatan jalur kursi roda untuk jamaah lansia/difabel.', 85000000.00, 62500000.00, 75, CURDATE() - INTERVAL 30 DAY, CURDATE() + INTERVAL 20 DAY, 'Panitia Pembangunan (Ir. H. Hendra)', 1, 'berjalan'),
(2, 'Pengadaan Sound System Line Array & Akustik Ruang Utama', 'Upgrade tata suara ruang utama agar suara imam dan kajian terdengar jernih tanpa gema di lantai 1 dan lantai 2.', 45000000.00, 18500000.00, 35, CURDATE() - INTERVAL 10 DAY, CURDATE() + INTERVAL 45 DAY, 'Bidang Sarana & Prasarana', 1, 'berjalan');

INSERT IGNORE INTO `tv_config` (`id`, `nama_tv`, `mode_tampilan`, `slide_index_aktif`, `durasi_slide_detik`, `running_text`, `pengumuman_judul`, `pengumuman_isi`, `show_keuangan`, `show_kajian`, `show_acara`, `show_proyek`) VALUES
(1, 'Smart TV Ruang Utama Lantai 1', 'auto_slide', 0, 12, 'Selamat datang di Masjid Al-Falah • Mohon menonaktifkan atau mengheningkan dering HP saat berada di ruang utama sholat • Salurkan Infaq & Wakaf Terbaik Anda melalui BSI 7123456789 a.n. DKM Masjid Al-Falah atau scan QRIS yang tersedia di tiang masjid.', 'Luruskan dan Rapatkan Shaf Sholat', 'Kesempurnaan sholat berjamaah terletak pada lurus dan rapatnya barisan shaf. Mari isi shaf terdepan terlebih dahulu.', 1, 1, 1, 1);
