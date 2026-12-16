<?php
declare(strict_types=1);

class Env
{
    private static bool $loaded = false;

    public static function load(?string $dir = null): void
    {
        if (self::$loaded) {
            return;
        }

        $searchDirs = [
            $dir,
            __DIR__ . '/..',         // api/
            __DIR__ . '/../..',      // root proyek
        ];

        $envFile = null;
        foreach ($searchDirs as $d) {
            if ($d && file_exists($d . '/.env')) {
                $envFile = $d . '/.env';
                break;
            }
        }

        if (!$envFile) {
            self::$loaded = true;
            return;
        }

        $lines = file($envFile, FILE_IGNORE_NEW_LINES | FILE_SKIP_EMPTY_LINES);
        if ($lines === false) {
            self::$loaded = true;
            return;
        }

        foreach ($lines as $line) {
            $line = trim($line);
            if ($line === '' || str_starts_with($line, '#')) {
                continue;
            }

            // Pisahkan KEY=VALUE pertama
            $parts = explode('=', $line, 2);
            if (count($parts) !== 2) {
                continue;
            }

            $key = trim($parts[0]);
            $val = trim($parts[1]);

            // Hapus tanda kutip jika ada
            if ((str_starts_with($val, '"') && str_ends_with($val, '"')) ||
                (str_starts_with($val, "'") && str_ends_with($val, "'"))) {
                $val = substr($val, 1, -1);
            }

            // Set ke environment jika belum dioverwrite sistem
            putenv("$key=$val");
            $_ENV[$key] = $val;
            $_SERVER[$key] = $val;
        }

        self::$loaded = true;
    }

    public static function get(string $key, ?string $default = null): ?string
    {
        self::load();
        $val = getenv($key);
        if ($val === false || $val === null || $val === '') {
            return $_ENV[$key] ?? $_SERVER[$key] ?? $default;
        }
        return (string) $val;
    }
}

