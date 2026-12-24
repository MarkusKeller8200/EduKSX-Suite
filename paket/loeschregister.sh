# Löschregister sichern und zurückholen, Notfallwege N1 bis N6 (EduKSX-Architektur, KONZEPT-NOTFALL). Wird von «eduksx»
# eingebunden, nicht von Hand ausführen.
#
# Jedes Register hat eine zufällige Kennung (secrets/<modul>/register_id). Sie steht als Marke an seinen Sicherungen, damit
# eine Datensicherung immer ihr eigenes Register findet, auch wenn ein neuer Server schon ein leeres gesichert hat.
# shellcheck shell=sh

register_marke() { printf '%s-%s' "$1" "$(cat "$2/$1/register_id" 2> /dev/null || echo unbekannt)"; } # modul ordner-der-schlüssel

register_stand() { find "$EDUKSX_DIR/loeschregister" -type f -exec cksum {} + | sort | cksum; }

register_sichern() {
    stand="$(register_stand)"
    ablage_bereit loeschregister || return 1
    for m in $(module); do
        [ -n "$(find "$EDUKSX_DIR/loeschregister/$m" -type f | head -n 1)" ] || continue
        restic loeschregister backup --quiet --host eduksx --tag "$(register_marke "$m" "$EDUKSX_DIR/secrets")" \
            "/suite/loeschregister/$m" || return 1
    done
    printf '%s' "$stand" > "$STATUS/.register"
}

register_aufraeumen() { # länger als die Daten: täglich 30 Tage, monatlich 13 Monate, je Register getrennt
    restic loeschregister forget --quiet --host eduksx --group-by host,paths,tags --keep-daily 30 --keep-monthly 13 --prune
}

register_nachfuehren() { # im Takt: eine neue Löschung innert weniger Minuten sichern (Selbst-Hosting §4.3a)
    [ "$(register_stand)" != "$(cat "$STATUS/.register" 2> /dev/null)" ] || return 0
    gescheitert=""
    if grep -q '"ergebnis":"fehler"' "$STATUS/loeschregister.json" 2> /dev/null; then gescheitert=1; fi
    # Nach einem Fehler nur alle fünf Minuten versuchen, sonst blockiert ein fehlendes Ziel den Dienst
    if [ -n "$gescheitert" ] && [ "$(($(date +%s) / 60 % 5))" != 0 ]; then return 0; fi
    if register_sichern; then
        ergebnis loeschregister ok "Löschregister gesichert"
    elif [ -z "$gescheitert" ]; then
        ergebnis loeschregister fehler "Löschregister nicht gesichert"
    fi
}

# Das Löschregister dieses Servers ist immer das neueste und bleibt. Nur auf einem neuen Server gehört die Sicherung zu einem
# anderen Register; dann gilt das neueste jenes Registers aus seiner eigenen Ablage.
gleiches_register() { # modul
    cmp -s "$EDUKSX_DIR/secrets/$1/register_id" "$EDUKSX_DIR/zurueck/suite/secrets/$1/register_id"
}

register_holen() { # modul ordner-der-schlüssel – nach zurueck/register/suite/loeschregister/<modul>
    restic loeschregister restore latest --quiet --tag "$(register_marke "$1" "$2")" --target /suite/zurueck/register \
        && [ -d "$EDUKSX_DIR/zurueck/register/suite/loeschregister/$1" ]
}

register_bereitlegen() { # modul – ohne Register kein Start (DB-Standard B3): lieber abbrechen als Gelöschtes zurückholen
    ! gleiches_register "$1" || return 0
    if grep -qx "$(register_marke "$1" "$EDUKSX_DIR/zurueck/suite/secrets")" "$EDUKSX_DIR/secrets/gesperrte-register" 2> /dev/null; then
        sagen "✗ $1: Diese Sicherung ist gesperrt. Sie stammt von vor dem neuen Löschregister, gelöschte Personen kämen zurück." >&2
        return 1
    fi
    register_holen "$1" "$EDUKSX_DIR/zurueck/suite/secrets" && return 0
    sagen "✗ $1: Zu dieser Sicherung gibt es kein Löschregister. Ohne Register wird sie nicht eingespielt." >&2
    return 1
}

register_einsetzen() { # modul
    rm -rf "$EDUKSX_DIR/loeschregister/$1"
    mkdir -p "$EDUKSX_DIR/loeschregister/$1"
    cp -a "$EDUKSX_DIR/zurueck/register/suite/loeschregister/$1/." "$EDUKSX_DIR/loeschregister/$1/"
    chown -R 33:33 "$EDUKSX_DIR/loeschregister/$1"
}

register_modul() { # modul einrichten|anwenden|pruefen
    dc exec -T -u www-data "$1" php artisan eduksx:loeschregister "--$2" --no-ansi < /dev/null
}

register_befehl() { # einrichten|anwenden
    for m in $(module); do register_modul "$m" "$1" || return 1; done
}

# --- Notfall ---------------------------------------------------------------------------------------------------------

beiseite() { # datei-oder-ordner name – nichts löschen, was im Notfall noch jemand braucht
    [ -e "$1" ] || return 0
    mkdir -p "$EDUKSX_DIR/notfall"
    mv "$1" "$EDUKSX_DIR/notfall/$(date +%Y%m%d-%H%M%S)-$2"
}

notfall_start() { # modul
    { starten && warten; } || fehler "$1 startet nicht. Mehr dazu: eduksx logs $1"
}

notfall_register_holen() { # N1: Register fehlt oder ist beschädigt, seine Sicherung ist da
    rm -rf "$EDUKSX_DIR/zurueck"
    register_holen "$1" "$EDUKSX_DIR/secrets" || fehler "Keine Sicherung des Löschregisters von $1 gefunden. Weiter mit: eduksx notfall register-neu $1"
    dc stop "$1" "$1-worker" "$1-scheduler"
    beiseite "$EDUKSX_DIR/loeschregister/$1" "loeschregister-$1"
    register_einsetzen "$1"
    rm -rf "$EDUKSX_DIR/zurueck"
    notfall_start "$1"
    register_modul "$1" pruefen || fehler "Auch das gesicherte Löschregister von $1 ist nicht lesbar. Schlüssel vom Blatt prüfen: eduksx notfall schluessel $1 erasure_key"
    ergebnis notfall ok "$1: Löschregister aus der Sicherung geholt (N1)"
}

notfall_register_neu() { # N3: Register und Sicherung davon verloren, Datenbank intakt
    ablage_bereit loeschregister || fehler "Zuerst muss das Ziel der Sicherung erreichbar sein."
    marke="$(register_marke "$1" "$EDUKSX_DIR/secrets")"
    [ "$(restic loeschregister snapshots --json --tag "$marke" | tr -d ' \n')" = '[]' ] \
        || fehler "Es gibt noch eine Sicherung des Löschregisters. Zuerst versuchen: eduksx notfall register-holen $1"
    bestaetigen "Neues, leeres Löschregister für $1? Alle bisherigen Sicherungen lassen sich danach nicht mehr einspielen."
    dc stop "$1" "$1-worker" "$1-scheduler"
    beiseite "$EDUKSX_DIR/loeschregister/$1" "loeschregister-$1"
    printf '%s\n' "$marke" >> "$EDUKSX_DIR/secrets/gesperrte-register"
    rm -f "$EDUKSX_DIR/secrets/$1/erasure_key" "$EDUKSX_DIR/secrets/$1/register_id"
    ordner_anlegen
    notfall_start "$1"
    register_modul "$1" einrichten || fehler "Neues Löschregister nicht eingerichtet."
    ergebnis notfall ok "$1: neues Löschregister, ältere Sicherungen gesperrt (N3)"
    sichern_mit_meldung notfall || fehler "Zurzeit gibt es keine brauchbare Sicherung. Ziel prüfen, dann: eduksx sichern"
    sagen "Der Schlüssel des Löschregisters ist neu. Das Wiederherstellungsblatt neu drucken: eduksx blatt"
}

notfall_daten_neu() { # N4: Daten und Sicherung verloren; das Modul beginnt leer, das Register gilt weiter
    bestaetigen "$1 ganz neu beginnen, ohne die bisherigen Daten?"
    dc stop "$1" "$1-worker" "$1-scheduler"
    beiseite "$EDUKSX_DIR/data/$1" "daten-$1"
    if postgres_an; then
        postgres_bereit || fehler "PostgreSQL läuft nicht."
        datenbank_weg "verloren_$1"
        echo "alter database \"$1\" rename to \"verloren_$1\"" | sql eduksx postgres || fehler "Datenbank nicht zur Seite gelegt."
    fi
    ordner_anlegen
    notfall_start "$1"
    { register_modul "$1" einrichten && register_modul "$1" anwenden; } || fehler "Löschregister nicht angewendet."
    ergebnis notfall ok "$1: neu begonnen, Löschregister angewendet (N4)"
    sagen "Nächster Schritt: eduksx admin $1, danach Inhalte aus Exporten einlesen."
}

notfall_schluessel() { # modul name – N2 und N6: Schlüssel vom Wiederherstellungsblatt eintragen
    case " $(modul_feld "$1" 4) " in *" $2 "*) ;; *) fehler "Schlüssel von $1: $(modul_feld "$1" 4)" ;; esac
    printf '%s vom Wiederherstellungsblatt: ' "$1 $2" >&2
    IFS= read -r wert || true
    [ "${#wert}" -ge 40 ] || fehler "Das ist kein Schlüssel vom Blatt. Nichts geändert."
    beiseite "$EDUKSX_DIR/secrets/$1/$2" "$1-$2"
    printf '%s' "$wert" > "$EDUKSX_DIR/secrets/$1/$2"
    ordner_anlegen
    dc up -d --force-recreate "$1" "$1-worker" "$1-scheduler" < /dev/null || true
    notfall_start "$1"
    ergebnis notfall ok "$1: Schlüssel $2 vom Blatt eingetragen"
}
