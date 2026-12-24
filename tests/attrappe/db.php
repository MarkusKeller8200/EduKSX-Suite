<?php

/** Datenbank des Moduls nach seiner Umgebung, für die Attrappe und für die Probe mit echten Modulen. */
function db(): PDO
{
    if (getenv('DB_CONNECTION') !== 'pgsql') {
        return new PDO('sqlite:'.getenv('DB_DATABASE'));
    }
    $pdo = new PDO('pgsql:host='.getenv('DB_HOST').';dbname='.getenv('DB_DATABASE'), getenv('DB_USERNAME'), file_get_contents(getenv('DB_PASSWORD_FILE')));
    $pdo->exec('set search_path = '.getenv('DB_USERNAME').', public');

    return $pdo;
}
