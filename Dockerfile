# syntax=docker/dockerfile:1.2

ARG PHP_VERSION=8.2
FROM php:${PHP_VERSION}-apache
LABEL org.opencontainers.image.source="https://github.com/carlesbarreda/docker-php-apache"


# ARG VERSION
# ARG BASEIMAGE
# FROM php:$VERSION-fpm-$BASEIMAGE

# ARG TARGETPLATFORM

ENV DEBIAN_FRONTEND noninteractive

 # Persistent dependencies
RUN set -eux; \
    \
    apt-get update; \
    apt-get install -y --no-install-recommends \
# Ghostscript is required for rendering PDF previews
        ghostscript \
        libldap-common \
    ; \
    rm -rf /var/lib/apt/lists/*

# Install dependencies

RUN set -ex; \
    \
    savedAptMark="$(apt-mark showmanual)"; \
    \
    apt-get update; \
    apt-get install -y --no-install-recommends \
		libbz2-dev libicu-dev libldap2-dev libldb-dev libpq-dev libxslt1-dev libzip-dev \
        # libc-client-dev \
		libkrb5-dev libfreetype6-dev libjpeg62-turbo-dev libpng-dev libwebp-dev libxpm-dev \
		libmagickwand-dev libmemcached-dev zlib1g-dev libzstd-dev libedit-dev libgmp-dev \
    ; \
	docker-php-ext-configure gd --with-freetype --with-jpeg --with-xpm --with-webp; \
	# PHP 8.4: IMAP extension moved from PHP Core to PECL
	# https://stackoverflow.com/questions/79444576/error-on-php-8-4-fpm-imap-package-install-with-dockerfile
	# https://php.watch/versions/8.4/imap-unbundled
	#docker-php-ext-configure imap --with-imap --with-imap-ssl --with-kerberos; \
	docker-php-ext-configure imap --with-imap-ssl --with-kerberos; \
	docker-php-ext-install -j$(nproc) \
		bz2 bcmath calendar exif gd gettext intl ldap mysqli pcntl pdo_mysql pdo_pgsql imap \
		shmop sockets sysvmsg sysvsem sysvshm xsl zip gmp; \
        # readline
	docker-php-ext-enable opcache; \
	# apcu imagick igbinary msgpack xdebug
	echo 'no' | pecl install apcu; \
	# imagick workaround
	#curl -L -o /tmp/imagick.tar.gz https://github.com/Imagick/imagick/archive/7088edc353f53c4bc644573a79cdcd67a726ae16.tar.gz \
	#curl -L -o /tmp/imagick.tar.gz https://github.com/Imagick/imagick/archive/refs/tags/3.7.0.tar.gz \
    #  && tar --strip-components=1 -xf /tmp/imagick.tar.gz \
    #  && phpize \
    #  && ./configure \
    #  && make \
    #  && make install \
    #  && echo "extension=imagick.so" > /usr/local/etc/php/conf.d/ext-imagick.ini \
    #  && rm -rf /tmp/*; \
	#pecl install imap; \
	pecl install imagick; \
	pecl install igbinary; \
	pecl install msgpack; \
	pecl install xdebug; \
    # imap
	docker-php-ext-enable apcu imagick igbinary msgpack xdebug; \
	# redis memcached
	echo 'yes\nyes\nyes' | pecl install redis; \
	echo 'no\nno\nno\nyes\nno\nyes\nno\nyes\nyes' | pecl install memcached; \
	docker-php-ext-enable redis memcached; \
    \
	# clean
	pecl clear-cache; \
    docker-php-source delete; \
	apt-get -y remove --purge \
		libbz2-dev libicu-dev libldap2-dev libpq-dev libxslt1-dev libzip-dev libc-client-dev libkrb5-dev \
		libfreetype6-dev libjpeg62-turbo-dev libpng-dev libwebp-dev libxpm-dev libmagickwand-dev \
		libmemcached-dev zlib1g-dev libzstd-dev libedit-dev libgmp-dev \
    ; \
    \
    apt-mark auto '.*' > /dev/null; \
    apt-mark manual $savedAptMark; \
    ldd "$(php -r 'echo ini_get("extension_dir");')"/*.so \
        | awk '/=>/ { print $3 }' \
        | sort -u \
        | xargs -r dpkg-query -S \
        | cut -d: -f1 \
        | sort -u \
        | xargs -rt apt-mark manual; \
    \
    apt-get purge -y --auto-remove -o APT::AutoRemove::RecommendsImportant=false; \
    rm -rf /var/lib/apt/lists/*

# set recommended PHP.ini settings
# see https://secure.php.net/manual/en/opcache.installation.php
ENV MAX_EXECUTION_TIME 600
ENV MEMORY_LIMIT 512M
ENV UPLOAD_LIMIT 2048K
RUN set -ex; \
    \
    { \
        echo ''; \
        echo 'TLS_REQCERT never'; \
    } >> /etc/ldap/ldap.conf; \
    \
    { \
        echo 'opcache.memory_consumption=128'; \
        echo 'opcache.interned_strings_buffer=8'; \
        echo 'opcache.max_accelerated_files=4000'; \
        echo 'opcache.revalidate_freq=2'; \
        echo 'opcache.fast_shutdown=1'; \
    } > $PHP_INI_DIR/conf.d/opcache-recommended.ini; \
    \
    { \
        echo 'session.cookie_httponly=1'; \
        echo 'session.use_strict_mode=1'; \
    } > $PHP_INI_DIR/conf.d/session-strict.ini; \
    \
    { \
        echo 'allow_url_fopen=Off'; \
        echo 'max_execution_time=${MAX_EXECUTION_TIME}'; \
        echo 'max_input_vars=10000'; \
        echo 'memory_limit=${MEMORY_LIMIT}'; \
        echo 'post_max_size=${UPLOAD_LIMIT}'; \
        echo 'upload_max_filesize=${UPLOAD_LIMIT}'; \
    } > $PHP_INI_DIR/conf.d/phpmyadmin-misc.ini; \
    \
    # https://wordpress.org/support/article/editing-wp-config-php/#configure-error-logging
    { \
# https://www.php.net/manual/en/errorfunc.constants.php
# https://github.com/docker-library/wordpress/issues/420#issuecomment-517839670
		echo 'error_reporting = (E_ERROR | E_WARNING | E_PARSE | E_CORE_ERROR | E_CORE_WARNING | E_COMPILE_ERROR | E_COMPILE_WARNING | E_RECOVERABLE_ERROR) & ~E_NOTICE & ~E_DEPRECATED'; \
		echo 'display_errors = Off'; \
		echo 'display_startup_errors = Off'; \
		echo 'log_errors = On'; \
		echo 'error_log = /dev/stderr'; \
		echo 'log_errors_max_len = 1024'; \
		echo 'ignore_repeated_errors = On'; \
		echo 'ignore_repeated_source = Off'; \
		echo 'html_errors = Off'; \
	} > $PHP_INI_DIR/conf.d/error-logging.ini

# ARG PHP_VERSION=8.2
# FROM php:${PHP_VERSION}-apache
# LABEL org.opencontainers.image.source="https://github.com/carlesbarreda/docker-php-apache"
# RUN set -eux; \
#     apt-get update; \
#     apt-get install -y --no-install-recommends libgmp-dev libldap2-dev libzip-dev unzip; \
#     docker-php-ext-configure ldap --with-libdir="lib/$(dpkg-architecture -qDEB_HOST_MULTIARCH)"; \
#     docker-php-ext-install -j"$(nproc)" gmp ldap zip; \
#     php -r 'foreach (["gmp","ldap","zip"] as $e) { if (!extension_loaded($e)) exit(1); }'; \
#     rm -rf /var/lib/apt/lists/*
