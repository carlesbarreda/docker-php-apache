#!/bin/sh
set -eu

PUID="${PUID:-$(id -u www-data)}"
PGID="${PGID:-$(id -g www-data)}"

case "$PUID:$PGID" in
    *[!0-9:]*)
        echo "PUID/PGID invalids" >&2
        exit 1
        ;;
esac

if [ "$PUID" -eq 0 ] || [ "$PGID" -eq 0 ]; then
    echo "No es permet utilitzar UID/GID 0" >&2
    exit 1
fi

if [ "$(id -u)" -eq 0 ]; then
    if [ "$(id -g www-data)" -ne "$PGID" ]; then
        groupmod -g "$PGID" www-data
    fi

    if [ "$(id -u www-data)" -ne "$PUID" ]; then
        usermod -u "$PUID" www-data
    fi

    [ -d /var/lib/php/sessions ] && chown -R www-data:www-data /var/lib/php/sessions
    [ -d /var/run/apache2 ] && chown -R www-data:www-data /var/run/apache2
    [ -d /var/lib/nginx ] && chown -R www-data:www-data /var/lib/nginx
    [ -d /var/log/nginx ] && chown -R www-data:www-data /var/log/nginx
fi

if [ "$#" -eq 0 ]; then
    if command -v nginx >/dev/null 2>&1 && command -v php-fpm >/dev/null 2>&1; then
        # Assegurem el directori del socket i arrenquem PHP-FPM en segon pla
        mkdir -p /var/run
        php-fpm -D
        set -- nginx -g "daemon off;"
    elif command -v apache2-foreground >/dev/null 2>&1; then
        set -- apache2-foreground
    elif command -v php-fpm >/dev/null 2>&1; then
        set -- php-fpm
    else
        set -- php -a
    fi
fi

exec docker-php-entrypoint "$@"