<?php

/** Webseite der Attrappe. */
$modul = getenv('MODUL');
switch (parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH)) {
    case '/up':
        echo 'ok';
        break;
    case '/health':
        $kaputt = (bool) getenv('KAPUTT');
        http_response_code($kaputt ? 503 : 200);
        header('Content-Type: application/json');
        echo json_encode(['status' => $kaputt ? 'fail' : 'ok', 'module' => $modul, 'version' => getenv('VERSION')]);
        break;
    default:
        header('Content-Type: text/plain');
        echo "Attrappe $modul ", getenv('APP_URL'), ' ', $_SERVER['HTTP_X_FORWARDED_PROTO'] ?? '-', ' ', $_SERVER['HTTP_HOST'], "\n";
}
