#!/bin/sh
# EduKSX-Suite @VERSION@ installieren: alle gewünschten Module mit einem Befehl (Linux-Server mit Docker, amd64).
#
#   less install.sh          # ansehen
#   sudo sh install.sh       # fragt Adresse, E-Mail, Module, Zertifikat und Ziel der Sicherung
#
#   --antworten DATEI        ohne Rückfragen, Beispiel in SELBST-HOSTEN.md
#   --paket DATEI            Paket von diesem Server statt von GitHub (z. B. ohne Internet)
#   --ordner ORDNER          Vorgabe /opt/eduksx
#   --ohne-signatur          nur für selbst gebaute Pakete
#
# Ein zweiter Lauf ändert keine Antworten und keine Daten; er prüft und startet die bestehende Installation.
set -eu
umask 077

VERSION="@VERSION@"
COSIGN="@COSIGN@"
QUELLE="MarkusKeller8200/EduKSX-Suite"
SIGNATUR="^https://github\\.com/$QUELLE/\\.github/workflows/probe\\.yml@refs/heads/main\$"

ORDNER=/opt/eduksx
ANTWORTEN=""
PAKET=""
OHNE_SIGNATUR=""

fehler() { printf '✗ %s\n' "$*" >&2; exit 1; }

while [ $# -gt 0 ]; do
    case "$1" in
        --antworten) ANTWORTEN="${2:?--antworten braucht eine Datei}"; shift ;;
        --paket) PAKET="${2:?--paket braucht eine Datei}"; shift ;;
        --ordner) ORDNER="${2:?--ordner braucht einen Ordner}"; shift ;;
        --ohne-signatur) OHNE_SIGNATUR=1 ;;
        *) fehler "Unbekannte Option $1" ;;
    esac
    shift
done

# --- Voraussetzungen -------------------------------------------------------------------------------------------------

[ "$(id -u)" = 0 ] || fehler "Bitte als root ausführen: sudo sh install.sh"
command -v docker > /dev/null || fehler "Docker fehlt. Anleitung: https://docs.docker.com/engine/install/"
docker compose version > /dev/null 2>&1 || fehler "Docker Compose fehlt (Paket docker-compose-plugin)."
docker info > /dev/null 2>&1 || fehler "Docker läuft nicht (systemctl start docker)."
for w in awk base64 flock sha256sum tar; do command -v "$w" > /dev/null || fehler "Das Programm $w fehlt."; done
[ "$(uname -m)" = x86_64 ] || fehler "Die Images gibt es nur für amd64 (x86_64), dieser Server ist $(uname -m)."
printf '%s' "$ORDNER" | grep -Eq '^/[A-Za-z0-9._/-]+$' || fehler "Ordner: ganzer Pfad ohne Leerzeichen und Sonderzeichen."

# --- Antworten -------------------------------------------------------------------------------------------------------

antwort() { # name – Wert aus der Antwortdatei; sie wird gelesen, nie ausgeführt
    [ -z "$ANTWORTEN" ] || sed -n "s/^$1=//p" "$ANTWORTEN" | tail -n 1
}

frage() { # name text vorgabe muster hinweis – Antwortdatei, sonst Rückfrage
    wert="$(antwort "$1")"
    while :; do
        if [ -z "$wert" ] && [ -z "$ANTWORTEN" ]; then
            printf '%s%s: ' "$2" "${3:+ [$3]}" > /dev/tty
            IFS= read -r wert < /dev/tty || fehler "Abgebrochen."
        fi
        wert="${wert:-$3}"
        if printf '%s\n' "$wert" | grep -Eq "^($4)\$"; then break; fi
        [ -z "$ANTWORTEN" ] || fehler "$1 fehlt oder ist ungültig: $5"
        printf '  %s\n' "$5" > /dev/tty
        wert=""
    done
    printf '%s' "$wert"
}

[ -z "$ANTWORTEN" ] || [ -f "$ANTWORTEN" ] || fehler "$ANTWORTEN gibt es nicht."

# --- Paket -----------------------------------------------------------------------------------------------------------

HIER="$(cd "$(dirname "$0")" && pwd)"
ABLAGE="$(mktemp -d)"
trap 'rm -rf "$ABLAGE"' EXIT

laden() { # adresse ziel
    if command -v curl > /dev/null; then curl -fsSL "$1" -o "$2"; else wget -q "$1" -O "$2"; fi
}

if [ -f "$ORDNER/.env" ]; then
    printf 'In %s gibt es bereits eine Installation. Antworten und Daten bleiben unverändert.\n' "$ORDNER"
    EDUKSX_DIR="$ORDNER" exec sh "$ORDNER/eduksx" einrichten
fi

if [ -z "$PAKET" ] && [ -f "$HIER/suite.env" ]; then
    QUELLORDNER="$HIER"                # aus dem ausgepackten Paket gestartet
else
    if [ -z "$PAKET" ]; then
        printf 'EduKSX-Suite %s laden …\n' "$VERSION"
        PAKET="$ABLAGE/eduksx-suite-$VERSION.tar.gz"
        for endung in "" .sha256 .sigstore.json; do
            laden "https://github.com/$QUELLE/releases/download/v$VERSION/eduksx-suite-$VERSION.tar.gz$endung" "$PAKET$endung" \
                || fehler "Paket nicht ladbar (Internet oder Proxy prüfen)."
        done
    fi
    [ -f "$PAKET" ] || fehler "$PAKET gibt es nicht."
    [ -f "$PAKET.sha256" ] || fehler "Prüfsumme $PAKET.sha256 fehlt."
    [ "$(cut -d ' ' -f 1 < "$PAKET.sha256")" = "$(sha256sum "$PAKET" | cut -d ' ' -f 1)" ] \
        || fehler "Prüfsumme stimmt nicht: Paket beschädigt oder verändert."
    if [ -z "$OHNE_SIGNATUR" ]; then
        [ -f "$PAKET.sigstore.json" ] || fehler "Signatur $PAKET.sigstore.json fehlt. Unsignierte Pakete werden abgelehnt."
        ordner="$(cd "$(dirname "$PAKET")" && pwd)"
        datei="$(basename "$PAKET")"
        docker run --rm --user 0 -e HOME=/tmp -e HTTPS_PROXY -v "$ordner:/eingang:ro" "$COSIGN" verify-blob "/eingang/$datei" \
            --bundle "/eingang/$datei.sigstore.json" --certificate-oidc-issuer https://token.actions.githubusercontent.com \
            --certificate-identity-regexp "${EDUKSX_SIGNATUR:-$SIGNATUR}" > /dev/null \
            || fehler "Signatur ungültig: Das Paket stammt nicht von EduKSX. Es wird nicht installiert."
    fi
    tar -xzf "$PAKET" -C "$ABLAGE"
    QUELLORDNER="$ABLAGE/eduksx-suite"
fi
VERSION="$(cat "$QUELLORDNER/VERSION")"
VERFUEGBAR="$(cut -d '|' -f 1 "$QUELLORDNER/module.liste" | tr '\n' ' ')"

# --- Fragen ----------------------------------------------------------------------------------------------------------

printf '\nEduKSX-Suite %s installieren\nVerfügbare Module: %s\n\n' "$VERSION" "$VERFUEGBAR"

DOMAIN="$(frage EDUKSX_DOMAIN 'Adresse der Suite, ohne https:// (die Module erhalten <modul>.<adresse>)' '' \
    '[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+' 'Beispiel: eduksx.schule.ch, in Kleinbuchstaben')"
EMAIL="$(frage EDUKSX_ADMIN_EMAIL 'E-Mail der verantwortlichen Person' '' '[^ @,]+@[^ @,]+\.[^ @,]+' 'Beispiel: informatik@schule.ch')"
MODULE="$(frage EDUKSX_MODULE 'Module, mit Komma getrennt' "$(printf '%s' "$VERFUEGBAR" | sed 's/ $//; s/ /,/g')" \
    '[a-z0-9]+(,[a-z0-9]+)*' 'Beispiel: glossary,registry')"
for m in $(printf '%s' "$MODULE" | tr ',' ' '); do
    case " $VERFUEGBAR" in *" $m "*) ;; *) fehler "Modul «$m» gibt es nicht. Verfügbar: $VERFUEGBAR" ;; esac
done
TLS="$(frage EDUKSX_TLS 'Zertifikat: auto (aus dem Internet erreichbar), intern (nur Schulnetz), eigen (eigene Dateien), proxy (vorhandener Proxy)' \
    auto 'auto|intern|eigen|proxy|lokal' 'auto, intern, eigen oder proxy')"
SICHERUNG="$(frage EDUKSX_SICHERUNG 'Ziel der Sicherung (Ordner, eingebundenes NAS oder s3:https://…)' "$ORDNER/sicherung" \
    '/[A-Za-z0-9._/-]+|s3:https://[^ ]+' 'ganzer Pfad ohne Leerzeichen oder s3:https://…')"

DATENBANK="$(frage EDUKSX_DATENBANK 'Datenbank: sqlite (eine Schule) oder postgres (Schulgemeinde, besonders schützenswerte Personendaten)' \
    sqlite 'sqlite|postgres' 'sqlite oder postgres; lässt sich später nicht umstellen')"

UPDATES="$(antwort EDUKSX_UPDATES)"
UPDATES="${UPDATES:-korrekturen}"

if [ "$TLS" = eigen ]; then
    for d in EDUKSX_ZERTIFIKAT EDUKSX_ZERTIFIKAT_SCHLUESSEL; do
        datei="$(frage "$d" "Datei für $d (PEM)" '' '/[^ ]+' 'ganzer Pfad zur Datei')"
        [ -f "$datei" ] || fehler "$datei gibt es nicht."
        mkdir -p "$ORDNER/caddy/zertifikat"
        case "$d" in *SCHLUESSEL) cp "$datei" "$ORDNER/caddy/zertifikat/schluessel.pem" ;; *) cp "$datei" "$ORDNER/caddy/zertifikat/zertifikat.pem" ;; esac
    done
fi

# --- Einrichten ------------------------------------------------------------------------------------------------------

mkdir -p "$ORDNER/versionen/$VERSION" "$ORDNER/secrets"
cp -R "$QUELLORDNER/." "$ORDNER/versionen/$VERSION/"

# Bestehende Sicherung übernehmen (neuer Server): Schlüssel vom Wiederherstellungsblatt
SCHLUESSEL="$(antwort EDUKSX_SICHERUNG_SCHLUESSEL)"
if [ -n "$SCHLUESSEL" ]; then printf '%s' "$SCHLUESSEL" > "$ORDNER/secrets/restic_password"; fi
# Zugang zu S3
for n in AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY; do
    w="$(antwort "$n")"
    if [ -n "$w" ]; then mkdir -p "$ORDNER/einstellungen"; printf '%s=%s\n' "$n" "$w" >> "$ORDNER/einstellungen/sicherung.env"; fi
done

{
    cat <<TEXT
# EduKSX-Suite – Einstellungen dieser Installation. Nach einer Änderung: eduksx start
EDUKSX_VERSION=$VERSION
EDUKSX_DOMAIN=$DOMAIN
EDUKSX_ADMIN_EMAIL=$EMAIL
EDUKSX_MODULE=$MODULE
# auto, intern, eigen oder proxy
EDUKSX_TLS=$TLS
# sqlite oder postgres; nach der Installation nicht mehr ändern
EDUKSX_DATENBANK=$DATENBANK
EDUKSX_SICHERUNG=$SICHERUNG
EDUKSX_SICHERUNG_STUNDE=02
EDUKSX_SICHERUNG_TAGE=30
# Automatische Updates: korrekturen (nur innerhalb derselben Jahr-Monat-Version) oder aus
EDUKSX_UPDATES=$UPDATES
EDUKSX_ZEITFENSTER=03
EDUKSX_QUELLE=$QUELLE
TEXT
    # Seltene Einstellungen nur, wenn sie in der Antwortdatei stehen
    for n in EDUKSX_PROJEKT EDUKSX_HTTP_PORT EDUKSX_HTTPS_PORT EDUKSX_PROXY_LISTEN EDUKSX_RESTIC_NETZ EDUKSX_SIGNATUR \
        EDUKSX_DATENSCHUTZ_URL EDUKSX_RECHTLICHES_URL \
        EDUKSX_WARTEZEIT EDUKSX_OHNE_PULL HTTPS_PROXY; do
        w="$(antwort "$n")"
        [ -z "$w" ] || printf '%s=%s\n' "$n" "$w"
    done
} > "$ORDNER/.env"

# Aufruf, der immer zur laufenden Version führt
cat > "$ORDNER/eduksx" <<TEXT
#!/bin/sh
EDUKSX_DIR="$ORDNER"
export EDUKSX_DIR
exec sh "\$EDUKSX_DIR/versionen/\$(sed -n 's/^EDUKSX_VERSION=//p' "\$EDUKSX_DIR/.env")/eduksx" "\$@"
TEXT
chmod 755 "$ORDNER/eduksx"
if [ "$ORDNER" = /opt/eduksx ]; then ln -sf "$ORDNER/eduksx" /usr/local/bin/eduksx; fi

sh "$ORDNER/eduksx" einrichten

cat <<TEXT

✓ EduKSX-Suite $VERSION läuft: https://$DOMAIN

Nächste Schritte:
  1. Wiederherstellungsblatt anzeigen, ausdrucken und sicher ablegen:   sudo $ORDNER/eduksx blatt
  2. Erstes Konto je Modul anlegen:                                     sudo $ORDNER/eduksx admin <modul>
  3. E-Mail-Versand eintragen in $ORDNER/einstellungen/alle.env, danach sudo $ORDNER/eduksx start
TEXT
case "$SICHERUNG" in
    "$ORDNER"/*) printf '\nHinweis: Die Sicherung liegt auf demselben Server. Für den Ernstfall ein NAS oder S3 in der Schweiz eintragen.\n' ;;
esac
