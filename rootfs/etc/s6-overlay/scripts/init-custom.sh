#!/usr/bin/env sh

#set -eux
set -eu

[ -f /etc/profile.d/custom_env.sh ] && . /etc/profile.d/custom_env.sh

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

    [ -d /var/lib/php/opcache ] && chown -R www-data:www-data /var/lib/php/opcache
    [ -d /var/lib/php/wsdlcache ] && chown -R www-data:www-data /var/lib/php/wsdlcache
    [ -d /var/lib/php/session ] && chown -R www-data:www-data /var/lib/php/session
    [ -d /var/log/php ] && chown -R www-data:www-data /var/log/php
    [ -d /var/run/apache2 ] && chown -R www-data:www-data /var/run/apache2
    [ -d /var/run ] && chown -R www-data:www-data /var/run
    [ -d /var/cache/nginx ] && chown -R www-data:www-data /var/cache/nginx
    [ -d /var/lib/nginx ] && chown -R www-data:www-data /var/lib/nginx
    [ -d /var/log/nginx ] && chown -R www-data:www-data /var/log/nginx
fi

if [ -d "/docker-init.d" ]; then
    for f in /docker-init.d/*; do
        [ -e "$f" ] || continue
        if [ -x "$f" ]; then
            echo "[init-custom] Executant script: $f"
            "$f"
        else
            echo "[init-custom] Ignorant (no executable): $f"
        fi
    done
fi