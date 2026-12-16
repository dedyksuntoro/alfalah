<?php
declare(strict_types=1);

class TvRemoteController
{
    public static function state(): void
    {
        $pdo = Database::getConnection();

        // Jika request berasal dari TV (mengirim ?client=tv), verifikasi token otorisasi perangkat TV
        if (($_GET['client'] ?? '') === 'tv') {
            self::verifyTvDevice();
            $pdo->exec('UPDATE tv_config SET last_tv_ping = NOW() WHERE id = 1');
        }

        $tvConfig = $pdo->query('SELECT * FROM tv_config WHERE id = 1 LIMIT 1')->fetch();
        $profile  = $pdo->query('SELECT * FROM masjid_profile WHERE id = 1 LIMIT 1')->fetch();
        if ($profile) {
            $profile['has_qris'] = !empty($profile['qris_data']) ? 1 : 0;
            unset($profile['qris_data']);
        }
        if (!empty($profile['nama_masjid']) && str_contains((string) $profile['nama_masjid'], "Jami'")) {
            $pdo->exec("UPDATE masjid_profile SET nama_masjid = 'Masjid Al-Falah' WHERE id = 1");
            $pdo->exec("UPDATE tv_config SET running_text = REPLACE(running_text, 'Masjid Jami'' Al-Falah', 'Masjid Al-Falah') WHERE id = 1");
            $profile['nama_masjid'] = 'Masjid Al-Falah';
            if (!empty($tvConfig['running_text'])) {
                $tvConfig['running_text'] = str_replace("Masjid Jami' Al-Falah", 'Masjid Al-Falah', (string) $tvConfig['running_text']);
            }
        }
        $sholatCfg = $pdo->query('SELECT * FROM waktu_sholat_config WHERE id = 1 LIMIT 1')->fetch();
        $waktuSholat = PrayerTimeCalculator::getTodaySchedule($sholatCfg ?: []);

        // Cek apakah TV dianggap online (ping dalam 30 detik terakhir)
        $isTvOnline = false;
        if (!empty($tvConfig['last_tv_ping'])) {
            $diff = time() - strtotime((string) $tvConfig['last_tv_ping']);
            $isTvOnline = ($diff >= 0 && $diff <= 30);
        }
        $tvConfig['is_tv_online'] = $isTvOnline;

        // Ringkasan Keuangan untuk TV
        $keuanganAll = $pdo->query("
            SELECT
                COALESCE(SUM(CASE WHEN tipe = 'pemasukan' THEN nominal ELSE 0 END), 0) AS total_pemasukan,
                COALESCE(SUM(CASE WHEN tipe = 'pengeluaran' THEN nominal ELSE 0 END), 0) AS total_pengeluaran
            FROM keuangan_transaksi
        ")->fetch();
        $bulanIni = date('Y-m');
        $stmtMonth = $pdo->prepare("
            SELECT
                COALESCE(SUM(CASE WHEN tipe = 'pemasukan' THEN nominal ELSE 0 END), 0) AS pemasukan_bulan_ini,
                COALESCE(SUM(CASE WHEN tipe = 'pengeluaran' THEN nominal ELSE 0 END), 0) AS pengeluaran_bulan_ini
            FROM keuangan_transaksi
            WHERE DATE_FORMAT(tanggal, '%Y-%m') = :bulan
        ");
        $stmtMonth->execute(['bulan' => $bulanIni]);
        $keuanganMonth = $stmtMonth->fetch();

        $transaksiTerbaru = $pdo->query("
            SELECT t.id, t.tipe, t.judul, t.nominal, t.tanggal, t.donatur_atau_penerima, k.nama_kategori
            FROM keuangan_transaksi t
            LEFT JOIN keuangan_kategori k ON t.kategori_id = k.id
            ORDER BY t.tanggal DESC, t.id DESC
            LIMIT 5
        ")->fetchAll();

        // Kajian, Acara, Proyek yang aktif untuk TV
        $kajianTv = $pdo->query("
            SELECT * FROM kajian
            WHERE tampil_di_tv = 1 AND status = 'aktif'
            ORDER BY tanggal ASC, id DESC
            LIMIT 6
        ")->fetchAll();

        $acaraTv = $pdo->query("
            SELECT * FROM acara
            WHERE tampil_di_tv = 1 AND status IN ('akan_datang', 'berlangsung')
            ORDER BY tanggal_mulai ASC, id DESC
            LIMIT 6
        ")->fetchAll();

        $proyekTv = $pdo->query("
            SELECT * FROM proyek
            WHERE tampil_di_tv = 1
            ORDER BY CASE WHEN status = 'selesai' THEN 1 ELSE 0 END ASC, id DESC
            LIMIT 6
        ")->fetchAll();

        foreach ($proyekTv as &$p) {
            $target = (float) $p['target_dana'];
            $terkumpul = (float) $p['dana_terkumpul'];
            $p['persentase_dana'] = $target > 0 ? round(min(100, ($terkumpul / $target) * 100), 1) : 0;
            $p['kekurangan_dana'] = max(0, $target - $terkumpul);
            $pct = ProyekController::hitungProgresPengerjaan($p);
            $p['persentase_pengerjaan'] = $pct;
            $p['persentase_fisik'] = $pct;
            if ($p['status'] === 'berjalan') {
                $p['status'] = 'pengerjaan';
            }
        }

        $donasiTv = $pdo->query("
            SELECT d.*,
                   p.nama_pos,
                   COALESCE((SELECT SUM(nominal) FROM keuangan_transaksi WHERE donasi_id = d.id AND tipe = 'pemasukan'), 0) AS donasi_masuk_aktual,
                   COALESCE((SELECT COUNT(*) FROM keuangan_transaksi WHERE donasi_id = d.id AND tipe = 'pemasukan'), 0) AS jumlah_donatur
            FROM donasi d
            LEFT JOIN keuangan_pos p ON d.pos_id = p.id
            WHERE d.tampil_di_tv = 1 AND d.status = 'aktif'
            ORDER BY d.id DESC
            LIMIT 6
        ")->fetchAll();

        foreach ($donasiTv as &$d) {
            $target = (float) $d['target_dana'];
            $terkumpul = (float) ($d['donasi_masuk_aktual'] ?: $d['dana_terkumpul']);
            $d['target_dana'] = $target;
            $d['dana_terkumpul'] = $terkumpul;
            $d['persentase_dana'] = $target > 0 ? round(min(100, ($terkumpul / $target) * 100), 1) : 0;
            $d['kekurangan_dana'] = max(0, $target - $terkumpul);
        }

        $bannerTv = [];
        try {
            $bannerTv = $pdo->query("
                SELECT id, judul, deskripsi, ukuran, lebar, tinggi, mime_type,
                       tampilkan_teks, urutan, tampil_di_tv, status, updated_at
                FROM banners
                WHERE tampil_di_tv = 1 AND status = 'aktif'
                ORDER BY urutan ASC, id DESC
                LIMIT 10
            ")->fetchAll();
            foreach ($bannerTv as &$b) {
                $b['id'] = (int) $b['id'];
                $b['lebar'] = (int) ($b['lebar'] ?? 1280);
                $b['tinggi'] = (int) ($b['tinggi'] ?? 720);
                $b['tampilkan_teks'] = (int) ($b['tampilkan_teks'] ?? 1);
            }
        } catch (Throwable $ignore) {}

        Response::json([
            'server_time' => date('Y-m-d H:i:s'),
            'tv_config'   => $tvConfig,
            'masjid'      => $profile,
            'waktu_sholat'=> $waktuSholat,
            'keuangan'    => [
                'saldo_akhir'           => (float) $keuanganAll['total_pemasukan'] - (float) $keuanganAll['total_pengeluaran'],
                'total_pemasukan'       => (float) $keuanganAll['total_pemasukan'],
                'total_pengeluaran'     => (float) $keuanganAll['total_pengeluaran'],
                'pemasukan_bulan_ini'   => (float) $keuanganMonth['pemasukan_bulan_ini'],
                'pengeluaran_bulan_ini' => (float) $keuanganMonth['pengeluaran_bulan_ini'],
                'transaksi_terbaru'     => $transaksiTerbaru,
            ],
            'kajian'  => $kajianTv,
            'acara'   => $acaraTv,
            'proyek'  => $proyekTv,
            'donasi'  => $donasiTv,
            'banners' => $bannerTv,
        ]);
    }

    public static function updateConfig(): void
    {
        JwtHelper::requirePermission('tv_remote', 'update');
        $body = Response::getJsonBody();
        $pdo = Database::getConnection();

        $fields = [
            'nama_tv', 'mode_tampilan', 'slide_index_aktif', 'durasi_slide_detik', 'volume_tv',
            'running_text', 'pengumuman_judul', 'pengumuman_isi',
            'show_keuangan', 'show_kajian', 'show_acara', 'show_proyek', 'show_donasi', 'show_banner'
        ];

        $sets = ['command_counter = command_counter + 1'];
        $params = [];
        foreach ($fields as $f) {
            if (array_key_exists($f, $body)) {
                $sets[] = "`$f` = :$f";
                $params[$f] = $body[$f];
            }
        }

        $sql = 'UPDATE tv_config SET ' . implode(', ', $sets) . ' WHERE id = 1';
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);

        $updated = $pdo->query('SELECT * FROM tv_config WHERE id = 1 LIMIT 1')->fetch();
        Response::json($updated, 'Pengaturan tampilan TV berhasil diperbarui.');
    }

    public static function sendCommand(): void
    {
        JwtHelper::requirePermission('tv_remote', 'update');
        $body = Response::getJsonBody();
        $command = trim((string) ($body['command'] ?? ''));
        $payload = isset($body['payload']) ? (string) $body['payload'] : null;

        if ($command === '') {
            Response::error('Perintah remote (command) wajib diisi.', 422);
        }

        $pdo = Database::getConnection();
        $current = $pdo->query('SELECT * FROM tv_config WHERE id = 1 LIMIT 1')->fetch();

        $newMode  = $current['mode_tampilan'] ?? 'auto_slide';
        $newSlide = (int) ($current['slide_index_aktif'] ?? 0);
        $newVol   = (int) ($current['volume_tv'] ?? 80);

        if ($command === 'next_slide') {
            $newSlide = ($newSlide + 1) % 6;
        } elseif ($command === 'prev_slide') {
            $newSlide = ($newSlide - 1 + 6) % 6;
        } elseif ($command === 'goto_slide') {
            $newSlide = max(0, (int) $payload);
        } elseif ($command === 'set_volume' && $payload !== null) {
            $newVol = max(0, min(100, (int) $payload));
        } elseif ($command === 'set_mode' && $payload) {
            $allowedModes = [
                'auto_slide', 'fokus_sholat', 'fokus_keuangan',
                'fokus_kajian', 'fokus_acara', 'fokus_proyek', 'fokus_donasi', 'fokus_qris', 'fokus_banner', 'pengumuman_penuh'
            ];
            if (in_array($payload, $allowedModes, true)) {
                $newMode = $payload;
            }
        }

        $stmt = $pdo->prepare('
            UPDATE tv_config SET
                mode_tampilan     = :mode,
                slide_index_aktif = :slide,
                volume_tv         = :vol,
                remote_command    = :cmd,
                remote_payload    = :payload,
                command_counter   = command_counter + 1
            WHERE id = 1
        ');
        $stmt->execute([
            'mode'    => $newMode,
            'slide'   => $newSlide,
            'vol'     => $newVol,
            'cmd'     => $command,
            'payload' => $payload,
        ]);

        $updated = $pdo->query('SELECT * FROM tv_config WHERE id = 1 LIMIT 1')->fetch();
        Response::json($updated, "Perintah '$command' berhasil dikirim ke TV Masjid.");
    }

    private static function verifyTvDevice(): ?array
    {
        // 1. Cek jika pengurus sedang login (misal pratinjau display TV di mobile/web)
        $bearer = JwtHelper::getBearerToken();
        if ($bearer !== null) {
            $userPayload = JwtHelper::verifyToken($bearer);
            if ($userPayload !== null) {
                return null; // Terverifikasi sebagai akun pengurus DKM
            }
        }

        // 2. Cek token perangkat TV dari header atau query
        $headers = function_exists('getallheaders') ? getallheaders() : [];
        $token = $headers['X-TV-Token']
            ?? $headers['x-tv-token']
            ?? $_SERVER['HTTP_X_TV_TOKEN']
            ?? $_GET['tv_token']
            ?? $_GET['token']
            ?? '';

        $token = trim((string) $token);
        if ($token === '') {
            Response::error('Layar TV belum terhubung. Silakan hubungkan TV terlebih dahulu menggunakan kode pairing.', 401, [
                'unauthorized_device' => true,
            ]);
        }

        $pdo = Database::getConnection();
        $stmt = $pdo->prepare('SELECT * FROM tv_devices WHERE device_token = :token AND is_paired = 1 LIMIT 1');
        $stmt->execute(['token' => $token]);
        $device = $stmt->fetch();

        if (!$device) {
            Response::error('Akses layar TV ini tidak valid atau telah dicabut oleh pengurus.', 401, [
                'unauthorized_device' => true,
            ]);
        }

        // Catat ping pada perangkat TV
        $stmtPing = $pdo->prepare('UPDATE tv_devices SET last_ping = NOW() WHERE id = :id');
        $stmtPing->execute(['id' => $device['id']]);

        return $device;
    }

    public static function requestPairing(): void
    {
        $body = Response::getJsonBody();
        $deviceName = trim((string) ($body['device_name'] ?? 'Smart TV Masjid'));
        if ($deviceName === '') {
            $deviceName = 'Smart TV Masjid';
        }

        $pdo = Database::getConnection();

        // Hapus kode yang belum dipair dan sudah lebih dari 24 jam
        $pdo->exec("DELETE FROM tv_devices WHERE is_paired = 0 AND created_at < DATE_SUB(NOW(), INTERVAL 24 HOUR)");

        // Buat 6 digit kode unik (misal 6 digit angka)
        $code = '';
        for ($i = 0; $i < 10; $i++) {
            $candidate = sprintf('%06d', random_int(100000, 999999));
            $exists = $pdo->prepare('SELECT id FROM tv_devices WHERE pairing_code = :c LIMIT 1');
            $exists->execute(['c' => $candidate]);
            if (!$exists->fetch()) {
                $code = $candidate;
                break;
            }
        }

        if ($code === '') {
            $code = sprintf('%06d', random_int(100000, 999999));
        }

        $ip = $_SERVER['REMOTE_ADDR'] ?? null;
        $stmt = $pdo->prepare('
            INSERT INTO tv_devices (device_name, pairing_code, is_paired, ip_address, created_at)
            VALUES (:name, :code, 0, :ip, NOW())
        ');
        $stmt->execute([
            'name' => $deviceName,
            'code' => $code,
            'ip'   => $ip,
        ]);

        Response::json([
            'pairing_code' => $code,
            'device_name'  => $deviceName,
            'status'       => 'waiting',
        ], 'Kode pairing TV berhasil dibuat.');
    }

    public static function checkPairingStatus(): void
    {
        $code = trim((string) ($_GET['code'] ?? ''));
        if ($code === '') {
            Response::error('Parameter kode pairing wajib diisi.', 422);
        }

        $pdo = Database::getConnection();
        $stmt = $pdo->prepare('SELECT * FROM tv_devices WHERE pairing_code = :code LIMIT 1');
        $stmt->execute(['code' => $code]);
        $device = $stmt->fetch();

        if (!$device) {
            Response::error('Kode pairing tidak ditemukan atau sudah kadaluarsa.', 404);
        }

        if ((int) $device['is_paired'] === 1 && !empty($device['device_token'])) {
            Response::json([
                'is_paired'    => true,
                'device_token' => $device['device_token'],
                'device_name'  => $device['device_name'],
                'paired_at'    => $device['paired_at'],
            ], 'Smart TV telah disetujui pengurus.');
        }

        Response::json([
            'is_paired' => false,
            'status'    => 'waiting',
        ], 'Menunggu persetujuan dari pengurus.');
    }

    public static function approvePairing(): void
    {
        $user = JwtHelper::requirePermission('tv_remote', 'update');
        $body = Response::getJsonBody();
        $code = trim(str_replace(['-', ' '], '', (string) ($body['pairing_code'] ?? $body['code'] ?? '')));
        $customName = trim((string) ($body['device_name'] ?? ''));

        if ($code === '') {
            Response::error('Kode pairing 6 digit wajib diisi.', 422);
        }

        $pdo = Database::getConnection();
        $stmt = $pdo->prepare('SELECT * FROM tv_devices WHERE pairing_code = :code LIMIT 1');
        $stmt->execute(['code' => $code]);
        $device = $stmt->fetch();

        if (!$device) {
            Response::error('Kode pairing tidak ditemukan. Periksa kembali 6 digit kode pada layar TV Masjid.', 404);
        }

        $token = $device['device_token'];
        if (empty($token)) {
            $token = bin2hex(random_bytes(32));
        }

        $deviceName = $customName !== '' ? $customName : $device['device_name'];

        $upd = $pdo->prepare('
            UPDATE tv_devices SET
                is_paired    = 1,
                device_token = :token,
                device_name  = :name,
                paired_by    = :userId,
                paired_at    = NOW(),
                last_ping    = NOW()
            WHERE id = :id
        ');
        $upd->execute([
            'token'  => $token,
            'name'   => $deviceName,
            'userId' => $user['id'] ?? null,
            'id'     => $device['id'],
        ]);

        Response::json([
            'id'          => (int) $device['id'],
            'device_name' => $deviceName,
            'paired_at'   => date('Y-m-d H:i:s'),
        ], 'Layar Smart TV Masjid berhasil dihubungkan!');
    }

    public static function devicesList(): void
    {
        JwtHelper::requirePermission('tv_remote', 'read');
        $pdo = Database::getConnection();

        $rows = $pdo->query('
            SELECT d.id, d.device_name, d.pairing_code, d.is_paired, d.paired_at, d.last_ping, d.ip_address,
                   u.nama AS paired_by_nama
            FROM tv_devices d
            LEFT JOIN users u ON d.paired_by = u.id
            WHERE d.is_paired = 1
            ORDER BY d.last_ping DESC, d.id DESC
        ')->fetchAll();

        $now = time();
        foreach ($rows as &$d) {
            $isOnline = false;
            if (!empty($d['last_ping'])) {
                $diff = $now - strtotime((string) $d['last_ping']);
                $isOnline = ($diff >= 0 && $diff <= 35);
            }
            $d['is_online'] = $isOnline;
        }

        Response::json($rows, 'Daftar perangkat TV terhubung berhasil dimuat.');
    }

    public static function revokeDevice(int $id): void
    {
        JwtHelper::requirePermission('tv_remote', 'update');
        $pdo = Database::getConnection();

        $stmt = $pdo->prepare('DELETE FROM tv_devices WHERE id = :id');
        $stmt->execute(['id' => $id]);

        Response::json(null, 'Akses Smart TV Masjid berhasil dicabut.');
    }
}

