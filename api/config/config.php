<?php
declare(strict_types=1);

date_default_timezone_set('Asia/Jakarta');

require_once __DIR__ . '/../core/Env.php';
Env::load();

return [
    'db' => [
        'host'     => Env::get('DB_HOST', '127.0.0.1'),
        'port'     => Env::get('DB_PORT', '3306'),
        'dbname'   => Env::get('DB_NAME', 'masjidal_dbase'),
        'username' => Env::get('DB_USER', 'root'),
        'password' => Env::get('DB_PASS', 'namadepanmu'),
        'charset'  => Env::get('DB_CHARSET', 'utf8mb4'),
    ],
    'jwt' => [
        'secret'     => Env::get('JWT_SECRET', 'alfalah_masjid_jwt_secret_key_2026_secure_token'),
        'issuer'     => Env::get('JWT_ISSUER', 'masjid-alfalah-api'),
        'expiration' => (int) Env::get('JWT_EXPIRATION', (string) (86400 * 30)),
    ],
];
