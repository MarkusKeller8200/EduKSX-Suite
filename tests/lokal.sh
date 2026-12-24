#!/bin/sh
# Prüft die Testanwendung für den eigenen Rechner (lokal-testen.sh) mit den echten Modulen. Braucht Docker; der Port 8480
# und das Volume «eduksx-lokal» müssen frei sein. Räumt nicht auf (läuft auf einem Wegwerf-Rechner).
set -eu
cd "$(dirname "$0")/.."

seite() { # modul-oder-leer pfad [weitere curl-optionen]
    h="${1:+$1.}eduksx.localhost"; p="$2"; shift 2
    curl -sS --noproxy '*' --resolve "$h:8480:127.0.0.1" "$@" "http://$h:8480$p"
}
pruefen() { # text teil was
    case "$1" in *"$2"*) echo "✓ $3" ;; *) echo "✗ $3: «$2» fehlt in «$1»"; exit 1 ;; esac
}

sh lokal-testen.sh
pruefen "$(seite '' /)" "<title>EduKSX</title>" "Startseite"
for m in glossary registry; do
    if seite "$m" / -L | grep -q "<title[^>]*>Laravel"; then echo "✗ $m: Name der Anwendung fehlt"; exit 1; fi
    # Ohne HTTPS: Weiterleitungen bleiben auf http mit Port, das Sitzungs-Cookie kommt ohne «Secure»
    kopf="$(seite "$m" / -L -o /dev/null -D - -w 'Ziel %{http_code} %{url_effective}')"
    pruefen "$kopf" "Ziel 200 http://$m.eduksx.localhost:8480/" "$m antwortet"
    if printf '%s' "$kopf" | grep -i '^set-cookie' | grep -qi '; *secure'; then echo "✗ $m: Cookie nur für HTTPS"; exit 1; fi
    if printf '%s' "$kopf" | grep -qi 'upgrade-insecure-requests'; then echo "✗ $m: Richtlinie erzwingt HTTPS"; exit 1; fi
    if seite "$m" / -L | grep -q "https://$m"; then echo "✗ $m: Seite verweist auf HTTPS"; exit 1; fi
done
[ "$(grep -c '^Einmalpasswort  .' einmalpasswort.txt)" = 2 ] || { echo "✗ Einmalpasswörter fehlen in der Datei"; exit 1; }
echo "✓ Einmalpasswörter für beide Module in der Datei"
for m in glossary registry; do
    # Anmelden wie im Browser: Cookies holen, Formular absenden. Ein falsches Passwort führt zurück zu /anmelden
    passwort="$(awk -v m="$m" '$1 == "Adresse" { da = index($2, "//" m ".") } da && $1 == "Einmalpasswort" { print $2; exit }' einmalpasswort.txt)"
    cookies="$(mktemp)"
    seite "$m" /anmelden -c "$cookies" -o /dev/null
    xsrf="$(awk '$6 == "XSRF-TOKEN" { print $7 }' "$cookies" | sed 's/%3D/=/g')"
    ziel="$(seite "$m" /anmelden -b "$cookies" -o /dev/null -w '%{http_code} %{redirect_url}' -H "X-XSRF-TOKEN: $xsrf" \
        -H "Referer: http://$m.eduksx.localhost:8480/anmelden" --data-urlencode email=admin@schule.example --data-urlencode "password=$passwort")"
    case "$ziel" in
        "302 "*/anmelden | [!3]*) echo "✗ $m: Anmeldung mit dem Einmalpasswort: $ziel"; exit 1 ;;
        *) echo "✓ $m: Anmeldung mit dem Einmalpasswort, weiter zu ${ziel#* }" ;;
    esac
done
vorher="$(cksum einmalpasswort.txt)"
sh lokal-testen.sh > /dev/null
[ "$vorher" = "$(cksum einmalpasswort.txt)" ] || { echo "✗ Zweiter Start ändert die Zugangsdaten"; exit 1; }
echo "✓ Zweiter Start behält Daten und Zugangsdaten"
sh lokal-testen.sh stop
echo "✓ Testanwendung geprüft"
