# syntax=docker/dockerfile:1.2

ARG PHP_VERSION=8.3
ARG PHP_VARIANT=fpm
ARG OS_VARIANT=alpine
ARG WITH_NGINX=true

FROM php:${PHP_VERSION}-${PHP_VARIANT}-${OS_VARIANT}

LABEL org.opencontainers.image.source="https://github.com/carlesbarreda/docker-php-apache"

ARG S6_OVERLAY_VERSION=3.2.3.2
ARG TARGETARCH
ARG TARGETVARIANT

ARG PHP_VARIANT
ARG OS_VARIANT
ARG WITH_NGINX

ENV COMPOSER_ALLOW_SUPERUSER=1
ENV COMPOSER_HOME=/composer
ENV COMPOSER_MAX_PARALLEL_HTTP=24
ENV COMPOSER_PROCESS_TIMEOUT=600

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

RUN set -eux; \
    if [ "${OS_VARIANT}" = "alpine" ]; then \
        apk add --no-cache \
            bash sed ghostscript imagemagick tzdata \
            libbz2 libintl icu-libs libldap libpq libxslt libzip c-client freetype libpng libjpeg-turbo \
            libxpm libwebp imagemagick-libs xz-libs zstd-libs libmemcached zlib gmp \
            openldap-clients shadow ca-certificates openssl tar gnupg \
        ; \
    else \
        apt-get update; \
        apt-get install -y --no-install-recommends \
            ghostscript \
            libldap-common \
            ldap-utils \
            ca-certificates \
            openssl \
            gnupg \
            busybox \
        ; \
        rm -rf /var/lib/apt/lists/*; \
    fi; \
    \
    case "${TARGETARCH}" in \
        "amd64") S6_ARCH="x86_64" ;; \
        "arm64") S6_ARCH="aarch64" ;; \
        "arm") \
            case "${TARGETVARIANT}" in \
                "v7") S6_ARCH="armhf" ;; \
                *) S6_ARCH="arm" ;; \
            esac ;; \
        *) echo "Arquitectura no suportada: ${TARGETARCH}"; exit 1 ;; \
    esac; \
    curl -fsSL "https://github.com/just-containers/s6-overlay/releases/download/v${S6_OVERLAY_VERSION}/s6-overlay-noarch.tar.xz" | tar -C / -Jxpf -; \
    curl -fsSL "https://github.com/just-containers/s6-overlay/releases/download/v${S6_OVERLAY_VERSION}/s6-overlay-${S6_ARCH}.tar.xz" | tar -C / -Jxpf -

RUN set -eux; \
    if [ "${OS_VARIANT}" = "alpine" ]; then \
        \
        apk add --no-cache --virtual .build-deps \
            $PHPIZE_DEPS \
            bzip2-dev gettext-dev icu-dev openldap-dev postgresql-dev libxslt-dev libzip-dev imap-dev \
            krb5-dev openssl-dev freetype-dev libpng-dev libjpeg-turbo-dev libxpm-dev libwebp-dev \
            libtool imagemagick-dev xz-dev zstd-dev libmemcached-dev zlib-dev gmp-dev \
            libedit-dev linux-headers \
            libpq-dev libxml2-dev oniguruma-dev \
        ; \
        \
        docker-php-source extract; \
        if [ -f /usr/src/php/ext/imap/config.m4 ]; then \
            PHP_OPENSSL=yes docker-php-ext-configure imap \
                --with-imap \
                --with-imap-ssl \
                --with-kerberos; \
            docker-php-ext-install -j$(nproc) imap; \
        else \
            mkdir -p /usr/src/php-imap; \
            cd /usr/src/php-imap; \
            pecl download imap; \
            tar -xf imap-*.tgz --strip-components=1; \
            phpize; \
            PHP_OPENSSL=yes ./configure \
                --with-imap \
                --with-imap-ssl \
                --with-kerberos; \
            make -j$(nproc); \
            make install; \
            cd /; \
            rm -rf /usr/src/php-imap; \
            docker-php-ext-enable imap; \
        fi; \
        \
        docker-php-ext-configure gd --with-freetype --with-jpeg --with-xpm --with-webp; \
        docker-php-ext-configure ldap; \
        docker-php-ext-install -j$(nproc) \
            bz2 bcmath calendar exif gd gettext gmp intl ldap mbstring mysqli pcntl \
            pdo_mysql pdo_pgsql shmop sockets sysvmsg sysvsem sysvshm xsl zip; \
        docker-php-ext-enable opcache || true; \
        \
        echo 'no' | pecl install apcu; \
        pecl install imagick; \
        pecl install igbinary; \
        pecl install msgpack; \
        docker-php-ext-enable apcu imagick igbinary msgpack; \
        pecl install xdebug && docker-php-ext-enable xdebug || true; \
        printf "yes\nyes\nyes\n" | pecl install redis; \
        printf "no\nno\nno\nyes\nno\nyes\nno\nyes\nyes\n" | pecl install memcached; \
        docker-php-ext-enable redis memcached; \
        \
        runDeps="$( \
            scanelf --needed --nobanner --format '%n#p' --recursive /usr/local/lib/php/extensions \
                | tr ',' '\n' \
                | sort -u \
                | awk 'system("[ -e /usr/local/lib/" $1 " ]") == 0 { next } { print "so:" $1 }' \
        )"; \
        apk add --no-cache --virtual .phpexts-rundeps $runDeps; \
        \
        pecl clear-cache; \
        rm -rf /tmp/pear; \
        docker-php-source delete; \
        apk del --no-network .build-deps; \
        \
    else \
        \
        savedAptMark="$(apt-mark showmanual)"; \
        \
        apt-get update; \
        apt-get install -y --no-install-recommends \
            libldap2-dev libonig-dev libssl-dev libkrb5-dev \
            libbz2-dev libicu-dev libldb-dev libpq-dev libxslt1-dev libzip-dev \
            libfreetype6-dev libjpeg62-turbo-dev libpng-dev libwebp-dev libxpm-dev \
            libmagickwand-dev libmemcached-dev zlib1g-dev libzstd-dev libedit-dev libgmp-dev \
        ; \
        \
        . /etc/os-release; \
        if [ "${VERSION_CODENAME}" = "bookworm" ]; then \
            apt-get install -y --no-install-recommends libc-client-dev; \
            IMAP_PREFIX="/usr"; \
        else \
            apt-get install -y --no-install-recommends \
                libpam0g-dev wget ca-certificates patch \
            ; \
            \
            mkdir -p /usr/src/uw-imap; \
            cd /usr/src/uw-imap; \
            wget -q https://clouds.archive.ubuntu.com/ubuntu/pool/universe/u/uw-imap/uw-imap_2007f~dfsg.orig.tar.gz; \
            wget -q https://clouds.archive.ubuntu.com/ubuntu/pool/universe/u/uw-imap/uw-imap_2007f~dfsg-7.1.debian.tar.xz; \
            tar -xf uw-imap_2007f~dfsg.orig.tar.gz --strip-components=1; \
            tar -xf uw-imap_2007f~dfsg-7.1.debian.tar.xz; \
            \
            for p in $(cat debian/patches/series); do \
                patch -p1 < "debian/patches/$p"; \
            done; \
            \
            echo 'y' | make -C src/osdep/unix slx SSLTYPE=unix EXTRACFLAGS="-fPIC -I/usr/include/openssl" || \
            echo 'y' | make slx SSLTYPE=unix EXTRACFLAGS="-fPIC -I/usr/include/openssl" || true; \
            test -f c-client/c-client.a; \
            \
            mkdir -p /usr/local/imap-2007f/include /usr/local/imap-2007f/lib; \
            cp c-client/*.h /usr/local/imap-2007f/include/; \
            cp c-client/c-client.a /usr/local/imap-2007f/lib/libc-client.a; \
            cd /; \
            rm -rf /usr/src/uw-imap; \
            IMAP_PREFIX="/usr/local/imap-2007f"; \
        \
        fi; \
        \
        docker-php-source extract; \
        if [ -f /usr/src/php/ext/imap/config.m4 ]; then \
            PHP_OPENSSL=yes docker-php-ext-configure imap \
                --with-imap="$IMAP_PREFIX" \
                --with-imap-ssl \
                --with-kerberos; \
            docker-php-ext-install -j$(nproc) imap; \
        else \
            mkdir -p /usr/src/php-imap; \
            cd /usr/src/php-imap; \
            pecl download imap; \
            tar -xf imap-*.tgz --strip-components=1; \
            phpize; \
            PHP_OPENSSL=yes ./configure \
                --with-imap="$IMAP_PREFIX" \
                --with-imap-ssl \
                --with-kerberos; \
            make -j$(nproc); \
            make install; \
            cd /; \
            rm -rf /usr/src/php-imap; \
            docker-php-ext-enable imap; \
        fi; \
        \
        docker-php-ext-configure gd --with-freetype --with-jpeg --with-xpm --with-webp; \
        docker-php-ext-configure ldap --with-libdir=lib/$(dpkg-architecture -qDEB_BUILD_MULTIARCH); \
        docker-php-ext-install -j$(nproc) \
            bz2 bcmath calendar exif gd gettext intl ldap mbstring mysqli pcntl pdo_mysql pdo_pgsql \
            shmop sockets sysvmsg sysvsem sysvshm xsl zip gmp; \
        docker-php-ext-enable opcache || true; \
        echo 'no' | pecl install apcu; \
        pecl install imagick; \
        pecl install igbinary; \
        pecl install msgpack; \
        docker-php-ext-enable apcu imagick igbinary msgpack; \
        pecl install xdebug && docker-php-ext-enable xdebug || true; \
        echo 'yes\nyes\nyes' | pecl install redis; \
        echo 'no\nno\nno\nyes\nno\nyes\nno\nyes\nyes' | pecl install memcached; \
        docker-php-ext-enable redis memcached; \
        \
        pecl clear-cache; \
        rm -rf /tmp/pear; \
        docker-php-source delete; \
        apt-get -y remove --purge \
            libldap2-dev libonig-dev libssl-dev libkrb5-dev \
            libbz2-dev libicu-dev libldb-dev libpq-dev libxslt1-dev libzip-dev \
            libfreetype6-dev libjpeg62-turbo-dev libpng-dev libwebp-dev libxpm-dev \
            libmagickwand-dev libmemcached-dev zlib1g-dev libzstd-dev libedit-dev libgmp-dev \
        ; \
        \
        if [ "${VERSION_CODENAME}" = "bookworm" ]; then \
            apt-get -y remove --purge libc-client-dev; \
        else \
            rm -rf /usr/local/imap-2007f; \
            apt-get -y remove --purge libpam0g-dev wget patch; \
        fi; \
        \
        ldd "$(php -r 'echo ini_get("extension_dir");')"/*.so \
            | awk '/=>/ { print $3 }' \
            | sort -u \
            | while read -r lib; do \
                dpkg-query -S "$(readlink -f "$lib")" 2>/dev/null || dpkg-query -S "$lib" 2>/dev/null || true; \
            done \
            | cut -d: -f1 \
            | sort -u \
            | xargs -rt apt-mark manual; \
        \
        apt-get purge -y --auto-remove -o APT::AutoRemove::RecommendsImportant=false; \
        rm -rf /var/lib/apt/lists/*; \
        \
    fi

RUN set -eux; \
    if [ "$PHP_VARIANT" = "fpm" ] && [ "${WITH_NGINX}" = "true" ]; then \
        if [ "${OS_VARIANT}" = "alpine" ]; then \
            apk add --no-cache nginx; \
        else \
            apt-get update; \
            apt-get install -y --no-install-recommends nginx; \
            rm -rf /var/lib/apt/lists/*; \
        fi; \
    fi

ENV MAX_EXECUTION_TIME=600
ENV MEMORY_LIMIT=512M
ENV OPCACHE_MEMORY=128
ENV UPLOAD_LIMIT=2048K
ENV TZ=Europe/Madrid
ENV PHP_FPM_LISTEN="php-fpm:9000"

COPY rootfs/ /

RUN set -eux; \
    \
    mkdir -p "${COMPOSER_HOME}"; \
    chown -R www-data:www-data "${COMPOSER_HOME}"; \
    \
    ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone; \
    \
    { \
        echo ''; \
        echo 'TLS_REQCERT demand'; \
    } >> /etc/ldap/ldap.conf; \
    \
    { \
        echo 'opcache.memory_consumption=${OPCACHE_MEMORY}'; \
        echo 'opcache.interned_strings_buffer=8'; \
        echo 'opcache.max_accelerated_files=4000'; \
        echo 'opcache.revalidate_freq=2'; \
    } > $PHP_INI_DIR/conf.d/zz-opcache-recommended.ini; \
    \
    { \
        echo 'session.cookie_httponly=1'; \
        echo 'session.use_strict_mode=1'; \
    } > $PHP_INI_DIR/conf.d/zz-session-strict.ini; \
    \
    { \
        echo 'date.timezone = ${TZ}'; \
        echo 'session.auto_start = 0'; \
        echo 'allow_url_fopen=Off'; \
        echo 'max_execution_time=${MAX_EXECUTION_TIME}'; \
        echo 'max_input_vars=10000'; \
        echo 'memory_limit=${MEMORY_LIMIT}'; \
        echo 'post_max_size=${UPLOAD_LIMIT}'; \
        echo 'upload_max_filesize=${UPLOAD_LIMIT}'; \
    } > $PHP_INI_DIR/conf.d/zz-php-misc.ini; \
    \
    { \
		echo 'error_reporting = (E_ERROR | E_WARNING | E_PARSE | E_CORE_ERROR | E_CORE_WARNING | E_COMPILE_ERROR | E_COMPILE_WARNING | E_RECOVERABLE_ERROR) & ~E_NOTICE & ~E_DEPRECATED'; \
		echo 'display_errors = Off'; \
		echo 'display_startup_errors = Off'; \
		echo 'log_errors = On'; \
		echo 'error_log = /dev/stderr'; \
		echo 'log_errors_max_len = 1024'; \
		echo 'ignore_repeated_errors = On'; \
		echo 'ignore_repeated_source = Off'; \
		echo 'html_errors = Off'; \
    } > $PHP_INI_DIR/conf.d/zz-error-logging.ini;

RUN set -eux; \
    \
    mkdir -p /etc/profile.d; \
    { \
        echo '#!/usr/bin/env sh'; \
        echo ''; \
        echo 'set -eux'; \
        echo ''; \
    } > /etc/profile.d/custom_env.sh; \
    chmod +x /etc/profile.d/custom_env.sh; \
    \
    if [ "$PHP_VARIANT" = "fpm" ]; then \
        if [ "${WITH_NGINX}" = "true" ]; then \
            ln -sf /dev/stdout /var/log/nginx/access.log; \
            ln -sf /dev/stderr /var/log/nginx/error.log; \
            if [ "${OS_VARIANT}" = "alpine" ]; then \
                sed -i 's/^user nginx;/user www-data;/' /etc/nginx/nginx.conf; \
                sed -i 's/^\tinclude \/etc\/nginx\/http\.d\/\*\.conf;/\t#include \/etc\/nginx\/http\.d\/\*\.conf;\n\tinclude \/etc\/nginx\/sites-enabled\/\*;/' /etc/nginx/nginx.conf; \
            else \
                mv /etc/nginx/sites-available/default /etc/nginx/sites-available/default.dist; \
            fi; \
            export PHP_FPM_LISTEN="unix:/var/run/php-fpm.sock"; \
            echo -e '\nexport PHP_FPM_LISTEN="unix:/var/run/php-fpm.sock"'; >> /etc/profile.d/custom_env.sh; \
        else \
            export PHP_FPM_LISTEN="php-fpm:9000"; \
            echo -e '\nexport PHP_FPM_LISTEN="php-fpm:9000"'; >> /etc/profile.d/custom_env.sh; \
        fi; \
        { \
            echo '[global]'; \
            echo 'daemonize = no'; \
            echo 'error_log = /proc/self/fd/2'; \
            echo ''; \
            echo '[www]'; \
            echo 'user = www-data'; \
            echo 'group = www-data'; \
            if [ "${WITH_NGINX}" = "true" ]; then \
                echo 'listen = /var/run/php-fpm.sock'; \
                echo 'listen.owner = www-data'; \
                echo 'listen.group = www-data'; \
                echo 'listen.mode = 0660'; \
            else \
                echo 'listen = 9000'; \
            fi; \
            echo 'access.log = /proc/self/fd/2'; \
            echo 'clear_env = no'; \
            echo 'catch_workers_output = yes'; \
            echo 'decorate_workers_output = no'; \
            echo 'pm = ondemand'; \
            echo 'pm.max_children = 8'; \
            echo 'pm.process_idle_timeout = 10s'; \
            echo 'pm.max_requests = 500'; \
        } > /usr/local/etc/php-fpm.d/zz-socket.conf; \
        mkdir -p /etc/nginx/http.d /etc/nginx/sites-available /etc/nginx/sites-enabled /etc/nginx/apps-available /etc/nginx/apps-enabled /var/www/html; \
        \
        SSL_DIR="${SSL_DIR:-/etc/ssl/private}"; \
        SSL_CERT="${SSL_CERT:-$SSL_DIR/fullchain.pem}"; \
        SSL_KEY="${SSL_KEY:-$SSL_DIR/privkey.pem}"; \
        SSL_CN="${SSL_CN:-localhost}"; \
        if [ "$(id -u)" -eq 0 ] && command -v openssl >/dev/null 2>&1; then \
            if [ ! -f "$SSL_CERT" ] || [ ! -f "$SSL_KEY" ]; then \
                mkdir -p "$(dirname "$SSL_CERT")" "$(dirname "$SSL_KEY")"; \
                openssl req -x509 -nodes -days 3650 -newkey rsa:2048 \
                    -keyout "$SSL_KEY" \
                    -out "$SSL_CERT" \
                    -subj "/CN=$SSL_CN" \
                    -addext "subjectAltName=DNS:$SSL_CN,DNS:localhost,IP:127.0.0.1" >/dev/null 2>&1; \
                chmod 600 "$SSL_KEY"; \
                chmod 644 "$SSL_CERT"; \
            fi; \
        fi; \
        \
        { \
            echo 'server {'; \
            echo '    listen 80;'; \
            echo '    listen 443 ssl;'; \
            echo '    server_name _;'; \
            echo ''; \
            echo '    root /var/www/html;'; \
            echo '    index index.php index.html;'; \
            echo ''; \
            echo '    # Certificats SSL (els mateixos que ja fas servir amb Apache)'; \
            echo '    ssl_certificate     /etc/ssl/private/fullchain.pem;'; \
            echo '    ssl_certificate_key /etc/ssl/private/privkey.pem;'; \
            echo ''; \
            echo '    # Límit de pujada coherent amb UPLOAD_LIMIT de PHP'; \
            echo '    client_max_body_size 2M;'; \
            echo ''; \
            echo "    set php_fpm_listener ${PHP_FPM_LISTEN};"; \
            echo ''; \
            echo '    # Carreguem la configuració modular'; \
            echo '    include /etc/nginx/apps-enabled/*.conf;'; \
            echo ''; \
            echo '    location / {'; \
            echo '        try_files $uri $uri/ /index.php?$query_string;'; \
            echo '    }'; \
            echo ''; \
            echo '    # Passa les peticions PHP al contenidor php-fpm pel port 9000'; \
            echo '    location ~ \.php$ {'; \
            echo '        try_files $uri =404;'; \
            echo '        fastcgi_pass ${php_fpm_listener};'; \
            echo '        fastcgi_index index.php;'; \
            echo '        include fastcgi_params;'; \
            echo '        fastcgi_param SCRIPT_FILENAME $document_root$fastcgi_script_name;'; \
            echo '        fastcgi_read_timeout 600s;'; \
            echo '    }'; \
            echo ''; \
            echo '    # Bloqueja l`accés a fitxers ocults (.htaccess, .git, etc.)'; \
            echo '    location ~ /\. {'; \
            echo '        deny all;'; \
            echo '    }'; \
            echo '}'; \
        } > /etc/nginx/sites-available/default; \
        ln -sf /etc/nginx/sites-available/default /etc/nginx/sites-enabled/default; \
        \
        if [ "${WITH_NGINX}" = "true" ]; then \
            touch /etc/s6-overlay/user-bundles.d/user/contents.d/init-custom; \
            touch /etc/s6-overlay/user-bundles.d/user/contents.d/nginx; \
            touch /etc/s6-overlay/user-bundles.d/user/contents.d/nginx-php; \
        else \
            touch /etc/s6-overlay/user-bundles.d/user/contents.d/init-custom; \
            touch /etc/s6-overlay/user-bundles.d/user/contents.d/php-fpm; \
        fi; \
    fi;

RUN set -eux; \
    \
    chmod +x /etc/s6-overlay/scripts/init-custom.sh \
             /etc/s6-overlay/s6-rc.d/nginx/run \
             /etc/s6-overlay/s6-rc.d/nginx/finish \
             /etc/s6-overlay/s6-rc.d/nginx-php/run \
             /etc/s6-overlay/s6-rc.d/nginx-php/finish \
    ; \
    \
    chmod +x /etc/s6-overlay/scripts/init-custom.sh \
             /etc/s6-overlay/s6-rc.d/php-fpm/run \
             /etc/s6-overlay/s6-rc.d/php-fpm/finish \
    ; \
    \
    chmod +x /docker-init.d/01-install-pla1.sh;  \
    chmod +x /docker-init.d/02-install-pma.sh;  \
    chmod +x /docker-init.d/03-install-tfm.sh;  \
    chmod +x /docker-init.d/04-install-lam.sh;  \
    chmod -x /docker-init.d/98-enable-ssl.sh;  \
    chmod +x /docker-init.d/99-generate-index.php.sh;  \
    \
    mv /bin/tar /bin/tar-bad; \
    ln -s /bin/busybox /bin/tar; \
    \
    if [ "${PHP_VARIANT}" = "apache" ]; then a2enmod rewrite ssl; fi

# Temporal fix for tar command. The fix involves moving the original tar command to a new location and creating a symbolic link to the busybox tar command.

ENTRYPOINT ["/init"]