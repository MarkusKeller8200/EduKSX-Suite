#!/bin/sh
# EduKSX-Suite auf dem eigenen Rechner ausprobieren (macOS, Linux; Windows: lokal-testen.bat). Braucht nur Docker.
#   sh lokal-testen.sh          bauen, installieren, starten: http://eduksx.localhost:8480
#   sh lokal-testen.sh stop     anhalten, Daten bleiben
# Nur erfundene Daten eingeben.
set -eu
cd "$(dirname "$0")"
lokal() {
    docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
        -v eduksx-lokal:/var/lib/docker/volumes/eduksx-lokal/_data eduksx-suite-lokal "$@"
}
docker info > /dev/null 2>&1 || { echo "✗ Docker läuft nicht. Bitte Docker starten und nochmals versuchen." >&2; exit 1; }
if [ "${1:-start}" != start ]; then lokal "$@"; exit 0; fi
docker build -q -f lokal/Dockerfile -t eduksx-suite-lokal . > /dev/null
lokal start
(umask 077 && lokal passwort > einmalpasswort.txt)
echo
echo "✓ Testanwendung: http://eduksx.localhost:8480"
echo "  Zugangsdaten:  $PWD/einmalpasswort.txt"
