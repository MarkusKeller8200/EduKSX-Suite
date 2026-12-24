#!/bin/sh
set -e
rolle="$(printenv "$(printf '%s' "$MODUL" | tr '[:lower:]' '[:upper:]')_ROLE" || echo web)"
for name in $(env | sed -n 's/^\([A-Z0-9_]*\)_FILE=.*/\1/p'); do
    test -s "$(printenv "${name}_FILE")" || { echo "Geheimnis $name fehlt"; exit 1; }
done
if [ "$rolle" != web ]; then exec "$@"; fi
mkdir -p "$(dirname "$DB_DATABASE")" "$EDUKSX_ERASURE_PATH"
php artisan migrieren
chown -R www-data:www-data storage "$EDUKSX_ERASURE_PATH"
exec "$@"
