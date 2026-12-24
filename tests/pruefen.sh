#!/bin/sh
# Schnelle Prüfungen der EduKSX-Suite (projekt.pruefbefehl, Workflow «pruefungen»): Shell, Python, Bau des Pakets, Compose
# und Caddy. Installation, Sicherung und Update prüft tests/probe.sh (Workflow «probe»).
# Docker und shellcheck sind auf den GitHub-Runnern vorhanden; fehlen sie lokal, nennt die letzte Zeile, was nicht geprüft ist.
set -eu
cd "$(dirname "$0")/.."

fehler=0
ohne=""
skripte="paket/eduksx lokal-testen.sh vm/dateien/usr/local/sbin/eduksx-vorbereiten $(find lokal paket tests vm -name '*.sh' | sort)"
for s in $skripte; do sh -n "$s" || fehler=1; done
if command -v shellcheck > /dev/null; then
    # shellcheck disable=SC2086
    shellcheck -s sh -x -P paket $skripte || fehler=1
else
    ohne="$ohne shellcheck"
fi

python3 -m unittest discover -s tests -p 'test_*.py' -q || fehler=1

if docker compose version > /dev/null 2>&1; then
    bau="$(mktemp -d)"
    trap 'rm -rf "$bau"' EXIT
    python3 werkzeuge/bauen.py --ausgabe "$bau" > /dev/null
    tar -xzf "$bau"/*.tar.gz -C "$bau"
    paket="$bau/eduksx-suite"
    for eingang in direkt proxy; do
        # shellcheck disable=SC2046  # Liste von Optionen
        env EDUKSX_DIR=/opt/eduksx EDUKSX_PAKET="$paket" EDUKSX_DOMAIN=suite.example EDUKSX_SCHEMA=https:// EDUKSX_TLS=auto \
            EDUKSX_APP_SCHEMA=https:// EDUKSX_COOKIE_SICHER=true \
            EDUKSX_ADMIN_EMAIL=informatik@schule.example EDUKSX_SICHERUNG_ORDNER=/sicherung \
            docker compose --project-directory "$bau" --env-file "$paket/suite.env" --profile werkzeug \
            -f "$paket/compose.yaml" -f "$paket/compose.$eingang.yaml" \
            $(for m in "$paket"/module/*.yaml; do printf ' -f %s' "$m"; done) \
            $([ "$eingang" = direkt ] || for m in "$paket"/compose.postgres.yaml "$paket"/module/postgres/*.yaml; do printf ' -f %s' "$m"; done) \
            config --quiet || fehler=1
    done
else
    ohne="$ohne compose"
fi

[ "$fehler" -eq 0 ] || { echo "✗ Prüfungen fehlgeschlagen"; exit 1; }
echo "✓ Prüfungen bestanden${ohne:+, nicht geprüft (Werkzeug fehlt):$ohne}"
