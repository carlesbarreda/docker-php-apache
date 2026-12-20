#!/bin/sh
set -e

# 1. Exemple de permisos base per a l'aplicació
if [ -d "/var/www/html" ]; then
    chown -R www-data:www-data /var/www/html
fi

# 2. Executar scripts personalitzats muntats a /docker-init.d (si existeix)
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
