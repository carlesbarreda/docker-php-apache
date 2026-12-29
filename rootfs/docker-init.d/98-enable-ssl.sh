#!/usr/bin/env sh

#set -eux
set -x

[ -f /etc/profile.d/custom_env.sh ] && . /etc/profile.d/custom_env.sh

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

[ -d /etc/nginx/http.d ] && NGINX_CONF="/etc/nginx/http.d/default.conf"
[ -d /etc/nginx/sites-available ] && NGINX_CONF="/etc/nginx/sites-available/default"

cat > "${NGINX_CONF}" <<EOF
server {
    listen 80;
    listen 443 ssl;
    server_name _;

    root /var/www/html;
    index index.php index.html;

    # Certificats SSL (els mateixos que ja fas servir amb Apache)
    ssl_certificate     /etc/ssl/private/fullchain.pem;
    ssl_certificate_key /etc/ssl/private/privkey.pem;

    # Límit de pujada coherent amb UPLOAD_LIMIT de PHP
    client_max_body_size 2M;

    set php_fpm_listener ${PHP_FPM_LISTEN};

    # Carreguem la configuració modular
    include /etc/nginx/apps-enabled/*.conf;

    location / {
        try_files \$uri \$uri/ /index.php?\$query_string;
    }

    # Passa les peticions PHP al contenidor php-fpm pel port 9000
    location ~ \.php\$ {
        try_files \$uri =404;
        fastcgi_pass \${php_fpm_listener};
        fastcgi_index index.php;
        include fastcgi_params;
        fastcgi_param SCRIPT_FILENAME \$document_root\$fastcgi_script_name;
        fastcgi_read_timeout 600s;
    }

    # Bloqueja l'accés a fitxers ocults (.htaccess, .git, etc.)
    location ~ /\. {
        deny all;
    }
}
EOF