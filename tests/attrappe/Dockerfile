# Attrappe eines Moduls für tests/probe.sh: gleiche Schnittstellen zur Suite wie die echten Images (Pfade, /up, /health,
# Umgebung, Benutzer 33, Löschregister), aber keine Fachfunktion. Wird nie veröffentlicht.
# Basis mit pdo_pgsql angeben, wenn die Paketquellen von Debian nicht erreichbar sind
ARG BASIS=php:8.5-cli
FROM $BASIS
USER root
RUN php -m | grep -q pdo_pgsql || { apt-get update -qq && apt-get install -y -qq --no-install-recommends libpq-dev > /dev/null \
    && docker-php-ext-install pdo_pgsql > /dev/null && rm -rf /var/lib/apt/lists/*; }
ARG MODUL
ARG VERSION
ARG KAPUTT=""
ENV MODUL=$MODUL VERSION=$VERSION KAPUTT=$KAPUTT \
    DB_CONNECTION=sqlite DB_DATABASE=/var/www/html/storage/app/database/$MODUL.sqlite
WORKDIR /var/www/html
COPY artisan db.php modul.php ./
COPY start.sh /usr/local/bin/start
# Nichts zu verlieren: sofort anhalten statt zehn Sekunden warten
STOPSIGNAL SIGKILL
HEALTHCHECK --interval=2s --timeout=5s --start-period=5s --retries=3 \
    CMD php -r 'exit(@file_get_contents("http://127.0.0.1/up") === false ? 1 : 0);'
ENTRYPOINT ["sh", "/usr/local/bin/start"]
CMD ["php", "-S", "0.0.0.0:80", "modul.php"]
