<?php
// Router lokal untuk `php -S 127.0.0.1:8080 -t web web/router.php` agar URL tanpa .html (/admin) berjalan
$path = parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH) ?: '/';
$file = __DIR__ . $path;
if ($path !== '/' && file_exists($file) && !is_dir($file)) {
    return false;
}
$htmlFile = __DIR__ . rtrim($path, '/') . '.html';
if ($path !== '/' && file_exists($htmlFile)) {
    readfile($htmlFile);
    return true;
}
readfile(__DIR__ . '/index.html');
return true;
