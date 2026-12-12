ARG PHP_VERSION=8.2
FROM php:${PHP_VERSION}-apache
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends libgmp-dev libldap2-dev libzip-dev unzip; \
    docker-php-ext-configure ldap --with-libdir="lib/$(dpkg-architecture -qDEB_HOST_MULTIARCH)"; \
    docker-php-ext-install -j"$(nproc)" gmp ldap zip; \
    php -r 'foreach (["gmp","ldap","zip"] as $e) { if (!extension_loaded($e)) exit(1); }'; \
    rm -rf /var/lib/apt/lists/*
