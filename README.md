# Sistem Informasi, Website & Smart TV Masjid Al-Falah Gadang

Platform terpadu Masjid Al-Falah yang terdiri dari **3 komponen** dengan **1 pintu REST API (JWT)**:
1. **`api/`** — Backend REST API PHP Native + MySQL + JWT (HS256) + Kalkulator Waktu Sholat Kemenag RI.
2. **`web/`** — Website Publik & Panel Admin Web (HTML/CSS/JS statis, bisa di-deploy di server terpisah dari API).
3. **`app/`** — Aplikasi Flutter (Mode Mobile Admin/Jamaah/Remote TV & Mode Smart TV Display 16:9).

---

## Struktur Direktori

- [`api/`](api/) — Backend REST API:
  - [`api/database/schema.sql`](api/database/schema.sql) — Skema database MySQL + data awal.
  - [`api/migrate.php`](api/migrate.php) — Script instalasi & migrasi database otomatis.
  - [`api/database/migrate_roles.php`](api/database/migrate_roles.php) — Migrasi tabel `roles` & hak akses RBAC.
  - [`api/core/Database.php`](api/core/Database.php) — Koneksi PDO + auto-migrasi kolom/tabel tambahan & akun `superadmin` bawaan.
  - [`api/index.php`](api/index.php) — Router utama REST API.
- [`web/`](web/) — Website Publik & Admin Web:
  - [`web/config.js`](web/config.js) — Konfigurasi **1 Base URL API** (`API_BASE_URL`).
  - [`web/index.html`](web/index.html) — Halaman publik (Program Amal, QRIS, Laporan Terbuka, Kabar & Kajian, Jadwal Shalat, Kalkulator Zakat).
  - [`web/admin.html`](web/admin.html) — Panel Admin Web dengan hak akses RBAC yang sama seperti aplikasi mobile.
- [`app/`](app/) — Aplikasi Flutter (Android Mobile & Android Smart TV).

---

## 1. Instalasi Database & Backend API (`api/`)

1. **Buat database MySQL/MariaDB** (misal `masjidal_dbase`):
   ```sql
   CREATE DATABASE masjidal_dbase CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
   ```
2. **Salin dan sesuaikan file environment API**:
   ```bash
   cp api/.env.example api/.env
   ```
   Edit `api/.env` dan sesuaikan `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASS`, serta `JWT_SECRET`.
3. **Jalankan migrasi database**:
   ```bash
   php api/migrate.php
   php api/database/migrate_roles.php
   ```
   > Saat `api/migrate.php` (atau endpoint API pertama kali) dijalankan, `Database.php` otomatis membuat seluruh tabel, kolom tambahan (seperti `banners`, `qris_mime`, `qris_data`), dan akun **Super Admin** bawaan.
4. **Jalankan server API** (lokal):
   ```bash
   php -S 0.0.0.0:8000 -t api api/index.php
   ```
   *(Di server produksi, arahkan web server Nginx/Apache ke folder `api/` dengan rewrite ke `index.php`).*

### Akun Login Bawaan
- **Username:** `superadmin`
- **Password:** `admin123`

*(Segera ganti password setelah login pertama melalui menu **Ganti Password** di aplikasi mobile atau Admin Web).*

---

## 2. Menambahkan Superuser / Admin Baru Setelah Database Terinstall

Anda dapat menambahkan akun baru dengan 2 cara:

1. **Melalui Admin Web / Aplikasi Mobile** *(Disarankan)*:
   - Login menggunakan akun `superadmin`.
   - Buka menu **Pengguna & Hak Akses** -> **+ Tambah Akun**, pilih peran (misal `Super Admin` atau peran khusus lain), lalu simpan.
2. **Melalui Terminal Server (PHP CLI)** jika belum sempat membuka UI:
   ```bash
   php -r '
   require "api/core/Response.php";
   require "api/core/Database.php";
   $db = Database::getConnection();
   $hash = password_hash("GantiPasswordKuat", PASSWORD_BCRYPT);
   $stmt = $db->prepare("INSERT INTO users (nama, username, email, password_hash, role, role_id, is_active) VALUES (?, ?, ?, ?, ?, 1, 1)");
   $stmt->execute(["Superuser Baru", "superuser2", "su2@masjidalfalah.id", $hash, "Super Admin"]);
   echo "Superuser berhasil ditambahkan!\n";
   '
   ```

---

## 3. Deploy & Menjalankan Website (`web/`)

Folder `web/` bersifat **statis murni** (tidak butuh PHP maupun database di server web) dan dapat diletakkan di **server terpisah** dari server API:

1. Edit [`web/config.js`](web/config.js) dan arahkan `API_BASE_URL` ke server API Anda:
   ```js
   window.ALFALAH_CONFIG = {
     API_BASE_URL: 'https://api.domainanda.com/api',
     APP_NAME: 'Masjid Al-Falah Gadang',
   };
   ```
2. **Testing Lokal:**
   ```bash
   php -S 127.0.0.1:8080 -t web
   ```
   Buka `http://127.0.0.1:8080` (publik) dan `http://127.0.0.1:8080/admin.html` (admin).
3. **Produksi:** Upload seluruh isi folder `web/` ke hosting statis / Nginx / Apache / Cloudflare Pages.

---

## 4. Menjalankan & Build Aplikasi Flutter (`app/`)

1. Siapkan file `app/.env` dari `app/.env.example` (jika ada) dan atur `API_BASE_URL`.
2. Jalankan perintah berikut:
   ```bash
   cd app
   flutter pub get
   flutter run
   ```
3. **Build Release Android (APK / AAB Play Console):**
   ```bash
   flutter build apk --release
   flutter build appbundle --release
   ```
4. **Deteksi Otomatis Perangkat (Mobile vs Smart TV):**
   - Aplikasi otomatis mendeteksi jenis perangkat melalui [`DeviceDetector`](app/lib/utils/device_detector.dart): perangkat **Android TV / Smart TV** langsung masuk ke layar display landscape 16:9 dengan pairing code, sedangkan **Smartphone** masuk ke dashboard admin & remote TV.
