# Datenbank der Module sichern, prüfen und zurückspielen. Wird von «eduksx» eingebunden, nicht von Hand ausführen.
# SQLite (Vorgabe): eine Datei je Modul. PostgreSQL (EDUKSX_DATENBANK=postgres): ein Container, darin je Modul eine eigene
# Datenbank mit eigenem Benutzer; Benutzer «eduksx» verwaltet und ist nur im Container ohne Passwort erreichbar.
# shellcheck shell=sh

postgres_an() { [ "${EDUKSX_DATENBANK:-sqlite}" = postgres ]; }

sql() { # benutzer datenbank – SQL von der Standardeingabe
    dc exec -T postgres psql -U "$1" -d "$2" -qAtX -v ON_ERROR_STOP=1
}

postgres_bereit() { # starten; Benutzer und Datenbank jedes Moduls anlegen, wenn sie fehlen
    dc up -d --quiet-pull postgres < /dev/null || return 1
    versuche=0
    # Über TCP: Beim allerersten Start läuft kurz ein vorläufiger Server, der nur im Container antwortet
    until dc exec -T postgres pg_isready -q -h 127.0.0.1 -U eduksx -d postgres < /dev/null 2> /dev/null; do
        versuche=$((versuche + 1))
        [ "$versuche" -lt 60 ] || { sagen "✗ PostgreSQL antwortet nicht." >&2; return 1; }
        sleep 1
    done
    for m in $(module); do
        [ -n "$(echo "select 1 from pg_roles where rolname = '$m'" | sql eduksx postgres)" ] \
            || echo "create role \"$m\" login" | sql eduksx postgres || return 1
        # Jedes Mal: Nach einer Wiederherstellung gilt das Passwort aus der Sicherung
        printf "alter role \"%s\" password '%s'\n" "$m" "$(cat "$EDUKSX_DIR/secrets/$m/db_password")" | sql eduksx postgres || return 1
        datenbank_vorhanden "$m" || datenbank_anlegen "$m" || return 1
        echo "create schema if not exists \"$m\"" | sql "$m" "$m" 2> /dev/null || return 1
    done
}

datenbank_vorhanden() { [ -n "$(echo "select 1 from pg_database where datname = '$1'" | sql eduksx postgres)" ]; }

datenbank_anlegen() { # name [modul] – gehört dem Modul, andere Module dürfen sich nicht verbinden
    printf 'create database "%s" owner "%s";\nrevoke all on database "%s" from public;\n' "$1" "${2:-$1}" "$1" | sql eduksx postgres
}

datenbank_weg() { echo "drop database if exists \"$1\" with (force)" | sql eduksx postgres 2> /dev/null; }

datenbank_kopieren() { # modul – stimmige Kopie nach data/<modul>/app/suite, ohne Sitzungen und Zwischenspeicher
    if ! postgres_an; then
        dc run --rm -T --no-deps --user www-data --entrypoint php "$1" < "$EDUKSX_PAKET/sicherung.php"
        return
    fi
    kopie="$EDUKSX_DIR/data/$1/app/suite"
    mkdir -p "$kopie"
    dc exec -T postgres pg_dump -U eduksx -d "$1" --format=custom --no-owner --no-privileges \
        --exclude-table-data='*.sessions' --exclude-table-data='*.cache' --exclude-table-data='*.cache_locks' \
        --exclude-table-data='*.federation_logout_marks' < /dev/null > "$kopie/datenbank.dump.neu" || return 1
    mv "$kopie/datenbank.dump.neu" "$kopie/datenbank.dump"
    chown 33:33 "$EDUKSX_DIR/data/$1/app" "$kopie" "$kopie/datenbank.dump"
}

datenbank_laden() { # modul datenbank – aus der zurückgeholten Sicherung in eine neue, leere Datenbank
    datenbank_weg "$2" && datenbank_anlegen "$2" "$1" || return 1
    dc exec -T postgres pg_restore -U "$1" -d "$2" --no-owner --no-privileges --exit-on-error \
        < "$EDUKSX_DIR/zurueck/suite/data/$1/app/suite/datenbank.dump"
}

datenbank_pruefen() { # modul – liegt die Kopie in der zurückgeholten Sicherung und ist sie lesbar?
    if postgres_an; then
        datenbank_laden "$1" "pruefung_$1" || return 1
        datenbank_weg "pruefung_$1"
        return
    fi
    # shellcheck disable=SC2016  # PHP-Variablen
    dc run --rm -T --no-deps --entrypoint php -v "$EDUKSX_DIR/zurueck/suite/data/$1/app/suite:/pruefung" "$1" \
        -r 'exit((new PDO("sqlite:/pruefung/datenbank.sqlite"))->query("pragma integrity_check")->fetchColumn() === "ok" ? 0 : 1);' \
        < /dev/null
}

datenbank_bereitlegen() { # modul – vor dem Umschalten: alles, was scheitern kann. Ändert nichts an den laufenden Daten
    kopie="$EDUKSX_DIR/zurueck/suite/data/$1/app/suite"
    if postgres_an; then art=dump; else art=sqlite; fi
    if [ ! -f "$kopie/datenbank.$art" ]; then
        if [ -d "$kopie" ]; then
            sagen "✗ $1: Die Sicherung stammt von einer Installation mit der anderen Datenbank (EDUKSX_DATENBANK)." >&2
        else
            sagen "✗ $1 fehlt in dieser Sicherung." >&2
        fi
        return 1
    fi
    if postgres_an; then datenbank_laden "$1" "neu_$1"; return; fi
    name="$(cat "$kopie/datenbank.name")"
    ziel="$EDUKSX_DIR/zurueck/suite/data/$1/${name#/var/www/html/storage/}"
    mkdir -p "$(dirname "$ziel")"
    cp "$kopie/datenbank.sqlite" "$ziel"
}

datenbank_umschalten() { # modul – die bereitgelegte Datenbank gilt, die bisherige heisst alt_<modul>
    postgres_an || return 0
    datenbank_weg "alt_$1" || return 1
    printf 'alter database "%s" rename to "alt_%s";\nalter database "neu_%s" rename to "%s";\n' "$1" "$1" "$1" "$1" | sql eduksx postgres
}

alte_daten_entfernen() { # nach einer geglückten Wiederherstellung
    for m in $(module); do
        rm -rf "$EDUKSX_DIR/data/$m.alt"
        if postgres_an; then datenbank_weg "alt_$m"; fi
    done
}
