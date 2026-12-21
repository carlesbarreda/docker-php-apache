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

# # 1. Exemple de permisos base per a l'aplicació
# if [ -d "/var/www/html" ]; then
#     chown -R www-data:www-data /var/www/html
# fi

# # 2. Executar scripts personalitzats muntats a /docker-init.d (si existeix)
# if [ -d "/docker-init.d" ]; then
#     for f in /docker-init.d/*; do
#         [ -e "$f" ] || continue
#         if [ -x "$f" ]; then
#             echo "[init-custom] Executant script: $f"
#             "$f"
#         else
#             echo "[init-custom] Ignorant (no executable): $f"
#         fi
#     done
# fi
