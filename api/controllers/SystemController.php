<?php
declare(strict_types=1);

class SystemController
{
    /**
     * Mengosongkan seluruh data berjalan (transaksi, proyek, donasi, kajian, acara, jamaah, banner, perangkat TV)
     * tanpa menghapus data master (users, roles, pos/kategori keuangan, asnaf, jenis kajian, profil masjid).
     * HARDCODED: Khusus akun Super Admin saja yang memiliki akses.
     */
    public static function resetDataBerjalan(): void
    {
        $authUser = JwtHelper::requireAuth();

        $username = strtolower(trim((string) ($authUser['username'] ?? '')));
        $role     = strtolower(trim((string) ($authUser['role'] ?? '')));
        $roleId   = (int) ($authUser['role_id'] ?? 0);

        // HARDCODED SECURITY CHECK: Khusus Super Admin saja
        $isSuperAdmin = ($username === 'superadmin' || $role === 'super_admin' || $role === 'super admin' || $roleId === 1);
        if (!$isSuperAdmin) {
            Response::error('Akses ditolak! Modul reset data berjalan khusus di-hardcode untuk Super Admin saja.', 403);
        }

        $pdo = Database::getConnection();

        try {
            // 1. Kosongkan semua tabel data berjalan
            $pdo->exec("SET FOREIGN_KEY_CHECKS = 0;");
            $tablesToTruncate = [
                'keuangan_transaksi',
                'proyek',
                'donasi',
                'kajian',
                'acara',
                'jamaah_anak',
                'jamaah',
                'banners',
                'tv_devices',
            ];
            foreach ($tablesToTruncate as $table) {
                $pdo->exec("TRUNCATE TABLE `{$table}`;");
            }
            $pdo->exec("SET FOREIGN_KEY_CHECKS = 1;");

            // 2. Reset Konfigurasi Smart TV ke kondisi bersih dan trigger refresh TV
            $pdo->exec("
                UPDATE `tv_config` SET
                    mode_tampilan = 'auto_slide',
                    durasi_slide_detik = 12,
                    pengumuman_judul = 'Luruskan & Rapatkan Shaf Sholat',
                    pengumuman_isi = 'Sesungguhnya kelurusan dan kerapatan barisan shaf merupakan bagian dari kesempurnaan sholat berjamaah.',
                    show_keuangan = 1,
                    show_kajian = 1,
                    show_proyek = 1,
                    show_acara = 1,
                    show_donasi = 1,
                    show_banner = 1,
                    command_counter = COALESCE(command_counter, 0) + 1
                WHERE id = 1
            ");

            Response::json([
                'reset_at'     => date('Y-m-d H:i:s'),
                'reset_by'     => $username,
                'cleared_tables' => $tablesToTruncate,
                'total_trans'  => 0,
                'total_jamaah' => 0,
                'total_proyek' => 0,
                'total_donasi' => 0,
                'total_kajian' => 0,
                'total_acara'  => 0,
                'total_banner' => 0,
            ], 'Seluruh data berjalan berhasil dibersihkan dan dikosongkan.');
        } catch (Throwable $e) {
            $pdo->exec("SET FOREIGN_KEY_CHECKS = 1;");
            Response::error('Gagal mereset data berjalan: ' . $e->getMessage(), 500);
        }
    }
}
