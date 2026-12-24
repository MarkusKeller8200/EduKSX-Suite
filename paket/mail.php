<?php

/**
 * Meldung der Suite per E-Mail, ohne Personendaten. Läuft im Image eines Moduls mit dessen Einstellungen (alle.env):
 *   php < mail.php        Empfänger, Betreff und Text in SUITE_AN, SUITE_BETREFF, SUITE_TEXT
 * Rückgabewert 3: Versand nicht eingerichtet, 1: Versand fehlgeschlagen.
 */
$host = getenv('MAIL_HOST');
$von = getenv('MAIL_FROM_ADDRESS');
if (! $host || ! $von) {
    fwrite(STDERR, "E-Mail-Versand nicht eingerichtet (MAIL_HOST und MAIL_FROM_ADDRESS).\n");
    exit(3);
}
$port = (int) (getenv('MAIL_PORT') ?: 587);
$tls = getenv('MAIL_SCHEME') === 'smtps' || $port === 465;
$an = getenv('SUITE_AN');
$inhalt = implode("\r\n", [
    'Date: '.date(DATE_RFC2822),
    "From: EduKSX-Suite <$von>",
    "To: <$an>",
    'Message-ID: <'.bin2hex(random_bytes(16)).'@'.substr(strrchr($von, '@'), 1).'>',
    'Subject: =?UTF-8?B?'.base64_encode(getenv('SUITE_BETREFF')).'?=',
    'Auto-Submitted: auto-generated',
    'MIME-Version: 1.0',
    'Content-Type: text/plain; charset=utf-8',
    'Content-Transfer-Encoding: base64',
    '',
    chunk_split(base64_encode(getenv('SUITE_TEXT'))),
]);
$strom = fopen('php://memory', 'w+');
fwrite($strom, $inhalt);
rewind($strom);
$c = curl_init(($tls ? 'smtps' : 'smtp')."://$host:$port/".gethostname());
curl_setopt_array($c, [
    CURLOPT_MAIL_FROM => "<$von>",
    CURLOPT_MAIL_RCPT => ["<$an>"],
    CURLOPT_UPLOAD => true,
    CURLOPT_INFILE => $strom,
    CURLOPT_TIMEOUT => 30,
    CURLOPT_PROXY => '',
    CURLOPT_RETURNTRANSFER => true,
    // Ein Passwort geht nie unverschlüsselt über das Netz
    CURLOPT_USE_SSL => getenv('MAIL_PASSWORD') ? CURLUSESSL_ALL : CURLUSESSL_TRY,
]);
if (getenv('MAIL_PASSWORD')) {
    curl_setopt($c, CURLOPT_USERNAME, getenv('MAIL_USERNAME'));
    curl_setopt($c, CURLOPT_PASSWORD, getenv('MAIL_PASSWORD'));
}
if (curl_exec($c) === false) {
    fwrite(STDERR, 'E-Mail nicht gesendet: '.curl_error($c)."\n");
    exit(1);
}
