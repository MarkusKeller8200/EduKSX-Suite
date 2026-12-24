#!/bin/sh
# Läuft im Container der Testanwendung (lokal/Dockerfile) und verwaltet eine Installation im Docker-Volume «eduksx-lokal».
#   start      installieren bzw. auf den gebauten Stand bringen und starten
#   stop       anhalten, Daten bleiben
#   passwort   Einmalpasswörter ausgeben (lokal-testen legt sie in eine Datei)
#   status     Zustand anzeigen
set -eu
umask 077

# Der Ordner des Volumes auf dem Docker-Rechner, hier unter demselben Pfad eingebunden: So sind alle Pfade, die der
# Installer an Docker gibt, auf beiden Seiten gleich.
ORDNER="$(docker volume inspect -f '{{.Mountpoint}}' eduksx-lokal)"
[ -d "$ORDNER" ] || { echo "✗ Volume eduksx-lokal ist nicht unter $ORDNER eingebunden." >&2; exit 1; }
PAKET="$(ls /paket/*.tar.gz)"

case "${1:-start}" in
    start)
        if [ -f "$ORDNER/.env" ]; then
            tar -xzf "$PAKET" -C /tmp
            version="$(cat /tmp/eduksx-suite/VERSION)"
            rm -rf "$ORDNER/versionen/$version"
            mkdir -p "$ORDNER/versionen"
            mv /tmp/eduksx-suite "$ORDNER/versionen/$version"
            sed -i "s/^EDUKSX_VERSION=.*/EDUKSX_VERSION=$version/" "$ORDNER/.env"
            sh "$ORDNER/eduksx" einrichten
        else
            cat > /tmp/antworten <<TEXT
EDUKSX_DOMAIN=eduksx.localhost
EDUKSX_ADMIN_EMAIL=admin@schule.example
EDUKSX_MODULE=glossary,registry
EDUKSX_TLS=lokal
EDUKSX_SICHERUNG=$ORDNER/sicherung
EDUKSX_PROJEKT=eduksx-lokal
EDUKSX_PROXY_LISTEN=127.0.0.1:8480
EDUKSX_UPDATES=aus
EDUKSX_OHNE_PULL=${EDUKSX_OHNE_PULL:-}
TEXT
            sh /paket/install.sh --antworten /tmp/antworten --paket "$PAKET" --ordner "$ORDNER" --ohne-signatur > /tmp/ausgabe \
                || { cat /tmp/ausgabe; exit 1; }
        fi
        for m in glossary registry; do
            # Merken, dass es das Konto gibt: Die Datei mit dem Einmalpasswort darf man löschen
            [ -e "$ORDNER/.konto-$m" ] || { sh "$ORDNER/eduksx" admin "$m" > /dev/null; touch "$ORDNER/.konto-$m"; }
        done
        sh "$ORDNER/eduksx" status
        ;;
    stop) sh "$ORDNER/eduksx" stop ;;
    status) sh "$ORDNER/eduksx" status ;;
    passwort)
        echo "Zugang zur Testanwendung http://eduksx.localhost:8480 (nur auf diesem Rechner, nur erfundene Daten)"
        for datei in "$ORDNER"/einmalpasswort-*.txt; do
            [ ! -f "$datei" ] || { printf '\n'; cat "$datei"; }
        done
        printf '\nSeite «System»: Benutzer system, Passwort %s\n' "$(cat "$ORDNER/secrets/system_password")"
        ;;
    *) echo "Befehle: start, stop, status, passwort" >&2; exit 2 ;;
esac
