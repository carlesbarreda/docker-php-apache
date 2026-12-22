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

SSL_DIR="${SSL_DIR:-/etc/ssl/private}"
SSL_CERT="${SSL_CERT:-$SSL_DIR/fullchain.pem}"
SSL_KEY="${SSL_KEY:-$SSL_DIR/privkey.pem}"
SSL_CN="${SSL_CN:-localhost}"

if [ "$(id -u)" -eq 0 ] && command -v openssl >/dev/null 2>&1; then
    if [ ! -f "$SSL_CERT" ] || [ ! -f "$SSL_KEY" ]; then
        mkdir -p "$(dirname "$SSL_CERT")" "$(dirname "$SSL_KEY")"
        openssl req -x509 -nodes -days 3650 -newkey rsa:2048 \
            -keyout "$SSL_KEY" \
            -out "$SSL_CERT" \
            -subj "/CN=$SSL_CN" \
            -addext "subjectAltName=DNS:$SSL_CN,DNS:localhost,IP:127.0.0.1" >/dev/null 2>&1
        chmod 600 "$SSL_KEY"
        chmod 644 "$SSL_CERT"
    fi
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