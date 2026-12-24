<?php

/** Kleinster Mailserver für die Probe: nimmt alles an und schreibt Empfänger, Betreff und Text ins Protokoll. */
$server = stream_socket_server('tcp://0.0.0.0:2525');
while ($c = stream_socket_accept($server, -1)) {
    fwrite($c, "220 probe\r\n");
    $daten = null;
    while (($zeile = fgets($c)) !== false) {
        $zeile = rtrim($zeile, "\r\n");
        if ($daten !== null) {
            if ($zeile !== '.') {
                $daten[] = $zeile;
                continue;
            }
            [$kopf, $text] = explode("\n\n", implode("\n", $daten), 2);
            preg_match('/^Subject: =\?UTF-8\?B\?(.*)\?=$/m', $kopf, $betreff);
            echo 'Betreff: ', base64_decode($betreff[1]), "\n", base64_decode($text), "\n";
            $daten = null;
        }
        if (stripos($zeile, 'RCPT TO:') === 0) {
            echo 'An: ', substr($zeile, 8), "\n";
        }
        if ($zeile === 'DATA') {
            $daten = [];
            fwrite($c, "354 weiter\r\n");
        } else {
            fwrite($c, $zeile === 'QUIT' ? "221 ende\r\n" : "250 ok\r\n");
        }
    }
}
