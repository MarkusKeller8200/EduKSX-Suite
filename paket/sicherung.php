<?php

/**
 * Stimmige Kopie der SQLite-Datenbank eines Moduls, auch im laufenden Betrieb. Läuft im Image des Moduls:
 *   php < sicherung.php           schreibt storage/app/suite/datenbank.sqlite
 * Sitzungen, Zwischenspeicher und Anmeldetoken gehören nicht in eine Sicherung und werden aus der Kopie gelöscht.
 */
$db = getenv('DB_DATABASE');
$ordner = '/var/www/html/storage/app/suite';
$kopie = $ordner.'/datenbank.sqlite';
if (getenv('DB_CONNECTION') !== 'sqlite' || ! $db || ! is_file($db)) {
    fwrite(STDERR, "Keine SQLite-Datenbank gefunden.\n");
    exit(1);
}
umask(0077);
if (! is_dir($ordner)) {
    mkdir($ordner, 0700, true);
}
if (is_file($kopie.'.neu')) {
    unlink($kopie.'.neu');
}
$quelle = new PDO('sqlite:'.$db, options: [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION, PDO::ATTR_TIMEOUT => 60]);
$quelle->exec('VACUUM INTO '.$quelle->quote($kopie.'.neu'));
$ziel = new PDO('sqlite:'.$kopie.'.neu', options: [PDO::ATTR_ERRMODE => PDO::ERRMODE_EXCEPTION]);
$tabellen = $ziel->query("select name from sqlite_master where type = 'table'")->fetchAll(PDO::FETCH_COLUMN);
foreach (array_intersect(['sessions', 'cache', 'cache_locks', 'federation_logout_marks'], $tabellen) as $tabelle) {
    $ziel->exec("delete from \"$tabelle\"");
}
$ziel->exec('vacuum');
$ergebnis = $ziel->query('pragma integrity_check')->fetchColumn();
$ziel = null;
if ($ergebnis !== 'ok' || ! rename($kopie.'.neu', $kopie)) {
    fwrite(STDERR, "Kopie der Datenbank ist nicht in Ordnung.\n");
    exit(1);
}
// Name der Datenbank für das Zurückspielen
file_put_contents($ordner.'/datenbank.name', $db);
