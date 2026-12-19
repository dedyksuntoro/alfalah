<?php
declare(strict_types=1);

// Jika terdapat vendor/autoload.php dari Composer, muat otomatis
if (file_exists(__DIR__ . '/vendor/autoload.php')) {
    require_once __DIR__ . '/vendor/autoload.php';
}

require_once __DIR__ . '/core/Response.php';
require_once __DIR__ . '/core/Database.php';
require_once __DIR__ . '/core/JwtHelper.php';
require_once __DIR__ . '/core/PrayerTimeCalculator.php';
require_once __DIR__ . '/core/ImageHelper.php';

require_once __DIR__ . '/controllers/AuthController.php';
require_once __DIR__ . '/controllers/WaktuSholatController.php';
require_once __DIR__ . '/controllers/KeuanganController.php';
require_once __DIR__ . '/controllers/KajianController.php';
require_once __DIR__ . '/controllers/AcaraController.php';
require_once __DIR__ . '/controllers/ProyekController.php';
require_once __DIR__ . '/controllers/DonasiController.php';
require_once __DIR__ . '/controllers/JamaahController.php';
require_once __DIR__ . '/controllers/BannerController.php';
require_once __DIR__ . '/controllers/LaporanController.php';
require_once __DIR__ . '/controllers/TvRemoteController.php';
require_once __DIR__ . '/controllers/UserController.php';
require_once __DIR__ . '/controllers/RoleController.php';
require_once __DIR__ . '/controllers/SystemController.php';
require_once __DIR__ . '/controllers/PublicController.php';

Response::cors();

$method = $_SERVER['REQUEST_METHOD'];
$uri    = parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH) ?: '/';

// Hilangkan prefix "/api" jika diakses lewat "/api/..."
$path = preg_replace('#^/api(?=/|$)#', '', $uri);
$path = '/' . trim($path, '/');

try {
    // 0. Health Check & Info API
    if ($path === '/' && $method === 'GET') {
        Response::json([
            'app'       => 'Sistem Informasi & Smart TV Masjid Al-Falah API',
            'version'   => '1.0.0',
            'auth'      => 'JWT (HS256)',
            'endpoints' => [
                'POST /api/auth/login',
                'GET  /api/auth/me',
                'GET  /api/masjid',
                'PUT  /api/masjid',
                'GET  /api/waktu-sholat',
                'PUT  /api/waktu-sholat',
                'GET  /api/keuangan',
                'POST /api/keuangan',
                'PUT  /api/keuangan/{id}',
                'DELETE /api/keuangan/{id}',
                'GET  /api/keuangan/kategori',
                'POST /api/keuangan/kategori',
                'GET  /api/kajian',
                'POST /api/kajian',
                'PUT  /api/kajian/{id}',
                'DELETE /api/kajian/{id}',
                'GET  /api/acara',
                'POST /api/acara',
                'PUT  /api/acara/{id}',
                'DELETE /api/acara/{id}',
                'GET  /api/proyek',
                'POST /api/proyek',
                'PUT  /api/proyek/{id}',
                'DELETE /api/proyek/{id}',
                'GET  /api/laporan',
                'GET  /api/tv/state',
                'PUT  /api/tv/config',
                'POST /api/tv/command',
            ],
        ], 'API Masjid Al-Falah aktif.');
    }

    // 0b. Endpoint Publik Read-Only Website
    if ($path === '/public/overview' && $method === 'GET') {
        PublicController::overview();
    }
    if (preg_match('#^/(kajian|acara|proyek|donasi)/(\d+)/image$#', $path, $m) && $method === 'GET') {
        ImageHelper::serve($m[1], (int) $m[2]);
    }

    // 1. Auth & Profil Masjid
    if ($path === '/auth/login' && $method === 'POST') {
        AuthController::login();
    }
    if ($path === '/auth/me' && $method === 'GET') {
        AuthController::me();
    }
    if ($path === '/auth/change-password' && $method === 'POST') {
        AuthController::changePassword();
    }
    if ($path === '/masjid/qris' && $method === 'GET') {
        AuthController::qrisImage();
    }
    if ($path === '/masjid' && $method === 'GET') {
        AuthController::getMasjidProfile();
    }
    if ($path === '/masjid' && in_array($method, ['PUT', 'POST'], true)) {
        AuthController::updateMasjidProfile();
    }

    // 2. Waktu Sholat (Otomatis / Manual)
    if ($path === '/waktu-sholat' && $method === 'GET') {
        WaktuSholatController::index();
    }
    if ($path === '/waktu-sholat' && in_array($method, ['PUT', 'POST'], true)) {
        WaktuSholatController::update();
    }

    // 3. Keuangan
    if ($path === '/keuangan/pos' && $method === 'GET') {
        KeuanganController::posList();
    }
    if ($path === '/keuangan/pos' && $method === 'POST') {
        KeuanganController::posStore();
    }
    if (preg_match('#^/keuangan/pos/(\d+)$#', $path, $m)) {
        $id = (int) $m[1];
        if (in_array($method, ['PUT', 'PATCH', 'POST'], true)) {
            KeuanganController::posUpdate($id);
        } elseif ($method === 'DELETE') {
            KeuanganController::posDestroy($id);
        }
    }

    if ($path === '/keuangan/kategori' && $method === 'GET') {
        KeuanganController::kategoriList();
    }
    if ($path === '/keuangan/kategori' && $method === 'POST') {
        KeuanganController::kategoriStore();
    }
    if (preg_match('#^/keuangan/kategori/(\d+)$#', $path, $m) && $method === 'DELETE') {
        KeuanganController::kategoriDestroy((int) $m[1]);
    }

    if ($path === '/keuangan' && $method === 'GET') {
        KeuanganController::index();
    }
    if ($path === '/keuangan' && $method === 'POST') {
        KeuanganController::store();
    }
    if (preg_match('#^/keuangan/(\d+)$#', $path, $m)) {
        $id = (int) $m[1];
        if (in_array($method, ['PUT', 'PATCH', 'POST'], true)) {
            KeuanganController::update($id);
        } elseif ($method === 'DELETE') {
            KeuanganController::destroy($id);
        }
    }

    // 4. Kajian
    if ($path === '/kajian/jenis' && $method === 'GET') {
        KajianController::getJenis();
    }
    if ($path === '/kajian/jenis' && $method === 'POST') {
        KajianController::storeJenis();
    }
    if ($path === '/kajian' && $method === 'GET') {
        KajianController::index();
    }
    if ($path === '/kajian' && $method === 'POST') {
        KajianController::store();
    }
    if (preg_match('#^/kajian/(\d+)$#', $path, $m)) {
        $id = (int) $m[1];
        if (in_array($method, ['PUT', 'PATCH', 'POST'], true)) {
            KajianController::update($id);
        } elseif ($method === 'DELETE') {
            KajianController::destroy($id);
        }
    }

    // 5. Acara
    if ($path === '/acara' && $method === 'GET') {
        AcaraController::index();
    }
    if ($path === '/acara' && $method === 'POST') {
        AcaraController::store();
    }
    if (preg_match('#^/acara/(\d+)$#', $path, $m)) {
        $id = (int) $m[1];
        if (in_array($method, ['PUT', 'PATCH', 'POST'], true)) {
            AcaraController::update($id);
        } elseif ($method === 'DELETE') {
            AcaraController::destroy($id);
        }
    }

    // 6. Proyek
    if ($path === '/proyek' && $method === 'GET') {
        ProyekController::index();
    }
    if ($path === '/proyek' && $method === 'POST') {
        ProyekController::store();
    }
    if (preg_match('#^/proyek/(\d+)/mutasi$#', $path, $m) && $method === 'GET') {
        ProyekController::mutasi((int) $m[1]);
    }
    if (preg_match('#^/proyek/(\d+)/catatan$#', $path, $m) && $method === 'POST') {
        ProyekController::catatTransaksi((int) $m[1]);
    }
    if (preg_match('#^/proyek/(\d+)$#', $path, $m)) {
        $id = (int) $m[1];
        if (in_array($method, ['PUT', 'PATCH', 'POST'], true)) {
            ProyekController::update($id);
        } elseif ($method === 'DELETE') {
            ProyekController::destroy($id);
        }
    }

    // 6b. Galang Dana & Donasi Sosial
    if ($path === '/donasi' && $method === 'GET') {
        DonasiController::index();
    }
    if ($path === '/donasi' && $method === 'POST') {
        DonasiController::store();
    }
    if (preg_match('#^/donasi/(\d+)/mutasi$#', $path, $m) && $method === 'GET') {
        DonasiController::mutasi((int) $m[1]);
    }
    if (preg_match('#^/donasi/(\d+)/catatan$#', $path, $m) && $method === 'POST') {
        DonasiController::catatTransaksi((int) $m[1]);
    }
    if (preg_match('#^/donasi/(\d+)$#', $path, $m)) {
        $id = (int) $m[1];
        if (in_array($method, ['PUT', 'PATCH', 'POST'], true)) {
            DonasiController::update($id);
        } elseif ($method === 'DELETE') {
            DonasiController::destroy($id);
        }
    }

    // 6c. Modul Jamaah
    if ($path === '/jamaah/asnaf' && $method === 'GET') {
        JamaahController::asnafList();
    }
    if ($path === '/jamaah/asnaf' && $method === 'POST') {
        JamaahController::asnafStore();
    }
    if ($path === '/jamaah' && $method === 'GET') {
        JamaahController::index();
    }
    if ($path === '/jamaah' && $method === 'POST') {
        JamaahController::store();
    }
    if (preg_match('#^/jamaah/(\d+)$#', $path, $m)) {
        $id = (int) $m[1];
        if ($method === 'GET') {
            JamaahController::show($id);
        } elseif (in_array($method, ['PUT', 'PATCH', 'POST'], true)) {
            JamaahController::update($id);
        } elseif ($method === 'DELETE') {
            JamaahController::destroy($id);
        }
    }

    // 6d. Modul Banner / Gambar Informasi TV
    if (preg_match('#^/banners/(\d+)/image$#', $path, $m) && $method === 'GET') {
        BannerController::image((int) $m[1]);
    }
    if ($path === '/banners' && $method === 'GET') {
        BannerController::index();
    }
    if ($path === '/banners' && $method === 'POST') {
        BannerController::store();
    }
    if (preg_match('#^/banners/(\d+)$#', $path, $m)) {
        $id = (int) $m[1];
        if (in_array($method, ['PUT', 'PATCH', 'POST'], true)) {
            BannerController::update($id);
        } elseif ($method === 'DELETE') {
            BannerController::destroy($id);
        }
    }

    // 7. Laporan
    if ($path === '/laporan' && $method === 'GET') {
        LaporanController::index();
    }
    if ($path === '/laporan/export-excel' && $method === 'GET') {
        LaporanController::exportExcel();
    }

    // 8. TV Display & Remote Control
    if ($path === '/tv/pairing/request' && $method === 'POST') {
        TvRemoteController::requestPairing();
    }
    if ($path === '/tv/pairing/check' && $method === 'GET') {
        TvRemoteController::checkPairingStatus();
    }
    if ($path === '/tv/pairing/approve' && $method === 'POST') {
        TvRemoteController::approvePairing();
    }
    if ($path === '/tv/devices' && $method === 'GET') {
        TvRemoteController::devicesList();
    }
    if (preg_match('#^/tv/devices/(\d+)$#', $path, $m) && $method === 'DELETE') {
        TvRemoteController::revokeDevice((int) $m[1]);
    }
    if ($path === '/tv/state' && $method === 'GET') {
        TvRemoteController::state();
    }
    if ($path === '/tv/config' && in_array($method, ['PUT', 'POST'], true)) {
        TvRemoteController::updateConfig();
    }
    if ($path === '/tv/command' && $method === 'POST') {
        TvRemoteController::sendCommand();
    }

    // 9. Manajemen Akun Pengguna & Peran / Role (Khusus Super Admin)
    if ($path === '/users' && $method === 'GET') {
        UserController::index();
    }
    if ($path === '/users' && $method === 'POST') {
        UserController::store();
    }
    if (preg_match('#^/users/(\d+)$#', $path, $m)) {
        $id = (int) $m[1];
        if (in_array($method, ['PUT', 'PATCH', 'POST'], true)) {
            UserController::update($id);
        } elseif ($method === 'DELETE') {
            UserController::destroy($id);
        }
    }

    if ($path === '/roles' && $method === 'GET') {
        RoleController::index();
    }
    if ($path === '/roles' && $method === 'POST') {
        RoleController::store();
    }
    if (preg_match('#^/roles/(\d+)$#', $path, $m)) {
        $id = (int) $m[1];
        if (in_array($method, ['PUT', 'PATCH', 'POST'], true)) {
            RoleController::update($id);
        } elseif ($method === 'DELETE') {
            RoleController::destroy($id);
        }
    }

    // 12. System Maintenance (Khusus Hardcoded Super Admin Saja)
    if ($path === '/system/reset-data' && $method === 'POST') {
        SystemController::resetDataBerjalan();
    }

    Response::error("Endpoint tidak ditemukan: $method $uri", 404);
} catch (Throwable $e) {
    Response::error('Terjadi kesalahan server: ' . $e->getMessage(), 500);
}

