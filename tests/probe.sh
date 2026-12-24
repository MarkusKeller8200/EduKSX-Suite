#!/bin/sh
# Ende-zu-Ende-Probe des Bundles auf diesem Rechner: bauen, installieren, sichern, wiederherstellen, aktualisieren.
# Braucht root, Docker und Python ab 3.11. Legt alles unter einem eigenen Projektnamen an und räumt am Schluss auf.
#
#   sh tests/probe.sh betrieb       Installation, Adressen, Module dazuschalten, Sicherung, neuer Server
#   sh tests/probe.sh update        Update, abgelehnte Pakete, Rücksprung nach einem fehlgeschlagenen Update, Dienst
#   sh tests/probe.sh echt [paket]  mit den veröffentlichten Images der Module; mit Paket genau dieses (sonst selbst gebaut)
#
# «betrieb» und «update» ersetzen die Module durch Attrappen (tests/attrappe): Sie prüfen alles, was die Suite selbst tut,
# aber nicht die Module, und gehen ohne Zugang zu ghcr.io. Die Teile dürfen gleichzeitig laufen.
set -eu
cd "$(dirname "$0")/.."

teil="${1:?Teil angeben: betrieb, update oder echt}"
case "$teil" in betrieb) port=8443 ;; update) port=8444 ;; echt) port=8445 ;; *) echo "Unbekannter Teil $teil"; exit 2 ;; esac
# PROBE_DATENBANK=postgres: alles mit PostgreSQL statt SQLite, auf eigenen Ports
[ "${PROBE_DATENBANK:-sqlite}" = sqlite ] || port=$((port + 10))
# Mit PROBE_SIGNATUR=1 (nur im Workflow, mit signiertem Paket) prüft der Installer die Signatur
ohne_signatur=1
[ -z "${PROBE_SIGNATUR:-}" ] || ohne_signatur=""
paket="${2:-}"
arbeit="$(mktemp -d /tmp/eduksx-probe.XXXXXX)"
ordner="$arbeit/suite"
v0="$(cat VERSION)"
export EDUKSX_PROJEKT="eduksx-probe-$$"

aufraeumen() {
    ergebnis=$?
    if [ "$ergebnis" != 0 ] && [ -f "$ordner/.env" ]; then
        echo "--- Protokolle"
        sh "$ordner/eduksx" logs 2>&1 | tail -n 60 || true
    fi
    if [ "${PROBE_BEHALTEN:-}" != 1 ]; then
        ids="$(docker ps -aq --filter "label=com.docker.compose.project=$EDUKSX_PROJEKT")"
        # shellcheck disable=SC2086
        [ -z "$ids" ] || docker rm -f $ids > /dev/null
        netze="$(docker network ls -q --filter "label=com.docker.compose.project=$EDUKSX_PROJEKT")"
        # shellcheck disable=SC2086
        [ -z "$netze" ] || docker network rm $netze > /dev/null
        rm -rf "$arbeit"
    fi
    exit "$ergebnis"
}
trap aufraeumen EXIT

schritt() { printf '\n=== %s\n' "$*"; }
gleich() { # erwartet ist was
    [ "$1" = "$2" ] || { echo "✗ $3: erwartet «$1», ist «$2»"; exit 1; }
    echo "✓ $3"
}
enthaelt() { # text teil was
    case "$1" in *"$2"*) echo "✓ $3" ;; *) echo "✗ $3: «$2» fehlt in «$1»"; exit 1 ;; esac
}
scheitert() { # was befehl … – der Befehl muss einen Fehler melden
    was="$1"
    shift
    if "$@" > "$arbeit/ausgabe" 2>&1; then echo "✗ $was: hätte scheitern müssen"; exit 1; fi
    echo "✓ $was: $(grep '✗' "$arbeit/ausgabe" | tail -n 1)"
}
eduksx() { sh "$ordner/eduksx" "$@"; }
abfrage() { # modul sql – erste Spalte der ersten Zeile, mit der Datenbank des Moduls
    # shellcheck disable=SC2016  # PHP-Variablen
    { cat tests/attrappe/db.php; printf '$e = db()->query(getenv("SQL")); echo $e->columnCount() ? $e->fetchColumn() : "";'; } \
        | docker exec -i -e "SQL=$2" -u www-data "$EDUKSX_PROJEKT-$1-1" php
}
modul() { m="$1"; shift; docker exec -u www-data "$EDUKSX_PROJEKT-$m-1" php artisan "$@"; }
seite() { # host pfad [weitere curl-optionen]
    h="$1"; p="$2"; shift 2
    curl -sS --noproxy '*' --cacert "$ordner/data/caddy/caddy/pki/authorities/local/root.crt" \
        --resolve "$h:$port:127.0.0.1" "$@" "https://$h:$port$p"
}

schritt "Paket bauen"
if [ "$teil" != echt ]; then
    for v in 1 2 3; do
        kaputt=""; [ "$v" = 3 ] && kaputt=1
        for m in glossary registry; do
            docker build -q -t "eduksx-attrappe/$m:$v" --build-arg "MODUL=$m" --build-arg "VERSION=0.0.$v" \
                --build-arg "KAPUTT=$kaputt" ${PROBE_BASIS:+--build-arg "BASIS=$PROBE_BASIS"} tests/attrappe > /dev/null
        done
    done
    bauen() { # version stand
        python3 werkzeuge/bauen.py --version "$1" --ausgabe "$arbeit/dist" \
            --ersatz "glossary=eduksx-attrappe/glossary:$2" --ersatz "registry=eduksx-attrappe/registry:$2" > /dev/null
        printf '%s' "$arbeit/dist/eduksx-suite-$1.tar.gz"
    }
    reihe="${v0%.*}"
    paket="$(bauen "$v0" 1)"
    neu="$reihe.$((${v0##*.} + 1))"
    paket_neu="$(bauen "$neu" 2)"
    paket_kaputt="$(bauen "$reihe.$((${v0##*.} + 2))" 3)"
    ohne_pull=1
    module=glossary
    [ "$teil" = betrieb ] || module=glossary,registry
elif [ -z "$paket" ]; then
    python3 werkzeuge/bauen.py --ausgabe "$arbeit/dist"
    paket="$arbeit/dist/eduksx-suite-$v0.tar.gz"
    ohne_pull=""
    module=glossary,registry
else
    ohne_pull=""
    module=glossary,registry
fi

schritt "Installieren"
cat > "$arbeit/antworten" <<TEXT
EDUKSX_DOMAIN=suite.example
EDUKSX_ADMIN_EMAIL=informatik@schule.example
EDUKSX_MODULE=$module
EDUKSX_TLS=intern
EDUKSX_DATENBANK=${PROBE_DATENBANK:-sqlite}
EDUKSX_SICHERUNG=$arbeit/nas
EDUKSX_PROJEKT=$EDUKSX_PROJEKT
EDUKSX_HTTP_PORT=$((port - 363))
EDUKSX_HTTPS_PORT=$port
EDUKSX_OHNE_PULL=$ohne_pull
EDUKSX_WARTEZEIT=${EDUKSX_WARTEZEIT:-300}
TEXT
scheitert "Paket ohne Signatur wird abgelehnt" sh "$(dirname "$paket")/install.sh" --antworten "$arbeit/antworten" \
    --paket "$(cp "$paket" "$paket.sha256" "$arbeit/" && echo "$arbeit/$(basename "$paket")")" --ordner "$ordner"
start="$(date +%s)"
sh "$(dirname "$paket")/install.sh" --antworten "$arbeit/antworten" --paket "$paket" --ordner "$ordner" \
    ${ohne_signatur:+--ohne-signatur}
echo "Dauer: $(($(date +%s) - start)) s"
gleich 600 "$(stat -c %a "$ordner/.env")" ".env nur für root lesbar"

schritt "Adressen"
startseite="$(seite suite.example /)"
enthaelt "$startseite" "<title>EduKSX</title>" "Startseite über HTTPS"
for datei in $(printf '%s' "$startseite" | grep -o '/[a-z]*/*[^"]*\.\(js\|css\|svg\)' | sort -u); do
    gleich 200 "$(seite suite.example "$datei" -o /dev/null -w '%{http_code}')" "Startseite: $datei"
done
enthaelt "$(seite suite.example /module.json)" '"schluessel":"glossary"' "Liste der Module"
gleich 200 "$(seite suite.example /zustand/glossary -o /dev/null -w '%{http_code}')" "Zustand Glossary"
gleich 401 "$(seite suite.example /system/ -o /dev/null -w '%{http_code}')" "Seite «System» nur mit Passwort"
gleich 401 "$(seite suite.example /system/stand.json -o /dev/null -w '%{http_code}')" "Stand nur mit Passwort"
stand="$(seite suite.example /system/stand.json -u "system:$(cat "$ordner/secrets/system_password")")"
enthaelt "$stand" '"zustand":"' "Stand mit Passwort"
printf '%s' "$stand" | python3 -m json.tool > /dev/null && echo "✓ Stand ist gültiges JSON"

schritt "Zweiter Lauf des Installers ändert nichts"
vorher="$(cat "$ordner/.env" "$ordner/secrets/glossary/app_key" "$ordner/secrets/restic_password" | sha256sum)"
sh "$(dirname "$paket")/install.sh" --antworten "$arbeit/antworten" --ordner "$ordner" > /dev/null
gleich "$vorher" "$(cat "$ordner/.env" "$ordner/secrets/glossary/app_key" "$ordner/secrets/restic_password" | sha256sum)" \
    "Einstellungen und Schlüssel unverändert"

if [ "$teil" = echt ]; then
    schritt "Echte Module"
    for m in glossary registry; do
        antwort="$(seite "$m.suite.example" / -L -o /dev/null -w '%{http_code}')"
        gleich 200 "$antwort" "$m: Startseite bzw. Anmeldung"
        echo "  /health: $(docker exec "$EDUKSX_PROJEKT-$m-1" php -r 'echo @file_get_contents("http://127.0.0.1/health", false, stream_context_create(["http" => ["ignore_errors" => true]]));' | cut -c 1-1500)"
        modul "$m" eduksx:loeschregister --pruefen
    done
    for m in glossary registry; do
        # Von eduksx/core kommen Zustand (/health) und Löschregister, auf die sich die Suite stützt
        docker exec "$EDUKSX_PROJEKT-$m-1" php -r '$p = array_column(json_decode(file_get_contents("vendor/composer/installed.json"), true)["packages"], "version", "name"); isset($p["eduksx/core"]) || exit(1); echo "✓ eduksx/core ", $p["eduksx/core"], "\n";'
        enthaelt "$(eduksx admin "$m" admin@schule.example)" "einmalpasswort-$m.txt" "$m: Konto angelegt"
        gleich 600 "$(stat -c %a "$ordner/einmalpasswort-$m.txt")" "$m: Einmalpasswort nur für root lesbar"
        grep -Eq '^Einmalpasswort  .{12,}$' "$ordner/einmalpasswort-$m.txt" || { echo "✗ $m: Einmalpasswort fehlt in der Datei"; exit 1; }
        scheitert "$m: vorhandene Datei bleibt" eduksx admin "$m" admin@schule.example
    done
    konten() { abfrage glossary "select count(*) from users"; }
    gleich 1 "$(konten)" "Administratorkonto angelegt"
    enthaelt "$(eduksx sichern)" "✓" "Sicherung"
    abfrage glossary "delete from users"
    gleich 0 "$(konten)" "Konto nach der Sicherung verloren"
    enthaelt "$(eduksx sicherung-testen)" "✓" "Sicherung lässt sich zurückspielen"
    eduksx wiederherstellen --ja
    gleich 1 "$(konten)" "Konto aus der Sicherung zurück"
    for m in glossary registry; do
        gleich 200 "$(seite "$m.suite.example" / -L -o /dev/null -w '%{http_code}')" "$m nach der Wiederherstellung"
    done
    eduksx status
    schritt "Probe mit echten Modulen bestanden"
    exit 0
fi

if [ "$teil" = betrieb ]; then

schritt "Modul dazuschalten"
enthaelt "$(seite glossary.suite.example /)" "Attrappe glossary https://glossary.suite.example https glossary.suite.example" "Glossary unter eigener Adresse"
eduksx modul ein registry > /dev/null
enthaelt "$(seite registry.suite.example /)" "Attrappe registry" "Registry dazugeschaltet"
if docker exec "$EDUKSX_PROJEKT-glossary-1" php -r 'exit(@file_get_contents("http://registry/up") ? 0 : 1);'; then
    echo "✗ Glossary erreicht die Registry direkt"; exit 1
fi
echo "✓ Module erreichen einander nicht"
docker stop -t 1 "$EDUKSX_PROJEKT-registry-1" > /dev/null
gleich 503 "$(seite registry.suite.example / -o "$arbeit/wartung" -w '%{http_code}')" "Wartungsseite bei angehaltenem Modul"
enthaelt "$(cat "$arbeit/wartung")" "Kurz nicht erreichbar" "Text der Wartungsseite"
gleich 503 "$(seite suite.example /zustand/registry -o /dev/null -w '%{http_code}')" "Startseite erkennt das angehaltene Modul"
enthaelt "$(eduksx status)" "läuft nicht" "Status nennt das angehaltene Modul"
eduksx start > /dev/null

schritt "Sicherung und Wiederherstellung"
modul glossary probe:person Anna
modul glossary probe:person Beat
modul registry probe:person Carla
eduksx sichern
modul glossary probe:loeschen 1
modul glossary probe:person Dora
eduksx sicherung-testen
gleich "Beat,Dora" "$(modul glossary probe:personen)" "Test der Sicherung lässt die Daten in Ruhe"
eduksx wiederherstellen --ja > /dev/null
gleich "Beat" "$(modul glossary probe:personen)" "Stand der Sicherung zurück, gelöschte Person bleibt gelöscht"
gleich "Carla" "$(modul registry probe:personen)" "Registry zurück"
gleich 0 "$(abfrage glossary "select count(*) from sessions")" \
    "Keine Sitzungen in der Sicherung"
if grep -rq Anna "$arbeit/nas"; then echo "✗ Klartext in der Sicherung"; exit 1; fi
echo "✓ Sicherung ist verschlüsselt"

schritt "Löschregister sofort gesichert"
modul registry probe:loeschen 1
docker exec "$EDUKSX_PROJEKT-dienst-1" sh "$ordner/eduksx" takt
eduksx wiederherstellen --ja > /dev/null
gleich "" "$(modul registry probe:personen)" "Löschung nach der letzten Datensicherung gilt weiter"
enthaelt "$(cat "$ordner/status/loeschregister.json")" "Löschregister gesichert" "Register im Takt gesichert"
modul registry probe:person Carla

schritt "Neuer Server: Wiederherstellung nur mit Sicherung und Blatt"
eduksx sichern
eduksx blatt | grep -q "$(cat "$ordner/secrets/restic_password")"
schluessel="$(cat "$ordner/secrets/restic_password")"
eduksx stop
docker compose -p "$EDUKSX_PROJEKT" down > /dev/null 2>&1
mv "$ordner" "$arbeit/alter-server"
sed -i "s/^EDUKSX_MODULE=.*/EDUKSX_MODULE=glossary,registry/" "$arbeit/antworten"
echo "EDUKSX_SICHERUNG_SCHLUESSEL=$schluessel" >> "$arbeit/antworten"
sh "$arbeit/dist/install.sh" --antworten "$arbeit/antworten" --paket "$paket" --ordner "$ordner" --ohne-signatur > /dev/null
gleich "" "$(modul glossary probe:personen)" "Neuer Server ist leer"
eduksx wiederherstellen --ja > /dev/null
gleich "Beat" "$(modul glossary probe:personen)" "Daten auf dem neuen Server"
gleich "Carla" "$(modul registry probe:personen)" "Daten der Registry auf dem neuen Server"

schritt "Notfall N1: Löschregister beschädigt, Sicherung vorhanden"
rm -f "$ordner"/loeschregister/glossary/loeschregister/*
eduksx notfall register-holen glossary > /dev/null
modul glossary eduksx:loeschregister --pruefen
echo "✓ Löschregister zurück"

schritt "Notfall N4: Daten verloren, Löschregister gilt weiter"
eduksx notfall daten-neu registry --ja > /dev/null
gleich "" "$(modul registry probe:personen)" "Registry beginnt leer"
gleich 1 "$(cat "$ordner"/loeschregister/registry/loeschregister/register.txt)" "Löschregister noch da"

schritt "Ältere Sicherung auf dem neuen Server"
erste="$(eduksx sicherungen | awk '$1 ~ /^[0-9a-f]{8}$/ { print $1; exit }')"
eduksx wiederherstellen "$erste" --ja > /dev/null
gleich "Beat" "$(modul glossary probe:personen)" "Löschregister aus der Sicherung gilt auch auf dem neuen Server"

schritt "Notfall N3: Löschregister und seine Sicherung verloren"
scheitert "Neues Register, solange es eine Sicherung gibt" eduksx notfall register-neu glossary --ja
rm -rf "$arbeit/nas/loeschregister"
rm -f "$ordner"/loeschregister/glossary/loeschregister/*
eduksx notfall register-neu glossary --ja > /dev/null
gleich "Beat" "$(modul glossary probe:personen)" "Laufende Daten unverändert"
scheitert "Alte Sicherung ist gesperrt" eduksx wiederherstellen "$erste" --ja
gleich "Beat" "$(modul glossary probe:personen)" "Daten nach dem abgelehnten Einspielen"
eduksx wiederherstellen --ja > /dev/null
gleich "Beat" "$(modul glossary probe:personen)" "Neue Sicherung lässt sich einspielen"

schritt "Meldung per E-Mail"
scheitert "Ohne Einstellungen" eduksx mail-test
netz="${EDUKSX_PROJEKT}_glossary"
docker run -d --name "$EDUKSX_PROJEKT-mail" --label "com.docker.compose.project=$EDUKSX_PROJEKT" --network "$netz" --network-alias mail.example \
    -v "$PWD/tests/mailserver.php:/m.php:ro" --entrypoint php "eduksx-attrappe/glossary:1" /m.php > /dev/null
printf 'MAIL_HOST=mail.example\nMAIL_PORT=2525\nMAIL_FROM_ADDRESS=noreply@schule.example\n' >> "$ordner/einstellungen/alle.env"
eduksx mail-test
mv "$arbeit/nas" "$arbeit/nas-weg"
sed -i 's#^EDUKSX_SICHERUNG=.*#EDUKSX_SICHERUNG=/dev/null/weg#' "$ordner/.env"
eduksx sichern > /dev/null 2>&1 || true
post="$(docker logs "$EDUKSX_PROJEKT-mail" 2>&1)"
enthaelt "$post" "An: <informatik@schule.example>" "Meldung an die verantwortliche Person"
enthaelt "$post" "Fehler: Sicherung fehlgeschlagen" "Meldung nennt die gescheiterte Sicherung"

else

modul glossary probe:person Beat

schritt "Update"
cp "$paket_neu" "$arbeit/falsch.tar.gz"
printf x >> "$arbeit/falsch.tar.gz"
cp "$paket_neu.sha256" "$arbeit/falsch.tar.gz.sha256"
scheitert "Verändertes Paket" eduksx update "$arbeit/falsch.tar.gz" --ja --ohne-signatur
scheitert "Unsigniertes Paket" eduksx update "$paket_neu" --ja
scheitert "Gleiche Version" eduksx update "$paket" --ja --ohne-signatur
# Auf dem gleichen Weg wie automatische Korrekturen: aus dem Container «dienst»
cp "$paket_neu" "$paket_neu.sha256" "$ordner/eingang/"
docker exec "$EDUKSX_PROJEKT-dienst-1" sh "$ordner/eduksx" update "$ordner/eingang/$(basename "$paket_neu")" --ja --ohne-signatur
enthaelt "$(eduksx status)" "0.0.2" "Neue Version läuft"
gleich "Beat" "$(modul glossary probe:personen)" "Daten nach dem Update"

schritt "Fehlgeschlagenes Update springt zurück"
sed -i 's/^EDUKSX_WARTEZEIT=.*/EDUKSX_WARTEZEIT=15/' "$ordner/.env"
scheitert "Kaputte Version" eduksx update "$paket_kaputt" --ja --ohne-signatur
sed -i 's/^EDUKSX_WARTEZEIT=.*/EDUKSX_WARTEZEIT=120/' "$ordner/.env"
gleich "EDUKSX_VERSION=$neu" "$(grep '^EDUKSX_VERSION=' "$ordner/.env")" "Vorherige Version eingetragen"
enthaelt "$(eduksx status)" "0.0.2" "Vorherige Version läuft"
gleich "Beat" "$(modul glossary probe:personen)" "Daten von vor dem Update, nicht verfälscht"

schritt "Dienst"
enthaelt "$(docker exec "$EDUKSX_PROJEKT-dienst-1" sh "$ordner/eduksx" sichern)" "✓" "Sicherung aus dem Dienst"
rm -f "$ordner/status/stand.json"
docker exec "$EDUKSX_PROJEKT-dienst-1" sh "$ordner/eduksx" takt
enthaelt "$(cat "$ordner/status/stand.json")" '"zustand":"ok"' "Dienst schreibt den Stand"

fi

schritt "Probe «$teil» bestanden"
