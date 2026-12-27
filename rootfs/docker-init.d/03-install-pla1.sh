#!/usr/bin/env sh

#set -eux
set -x

WEB_USER="www-data"
WEB_GROUP="www-data"

PKG_USER="leenooks"
PKG_NAME="phpLDAPadmin"
PKG_BRANCH="BRANCH-1.2"
PKG_URL="https://github.com/${PKG_USER}/${PKG_NAME}/archive/refs/heads/${PKG_BRANCH}.tar.gz"

#PKG_PATH="/var/www/html/pla1"
PKG_PATH="/var/www/apps/pla1"

if [ ! -d "${PKG_PATH}" ]; then
	TMP="/tmp/${PKG_NAME}-${PKG_BRANCH}"
	curl -fsSL "${PKG_URL}" | tar -C "$(dirname "${TMP}")" --no-same-owner --no-same-permissions -zxpf -

	sed -i 's/1\.2\.6\.6/1.2.6.7/' "${TMP}/VERSION"
	sed -i '116,118s/^/#/' "${TMP}/lib/common.php"
	sed -i '148s/./#c/3' "${TMP}/lib/functions.php"
	sed -i '161i\
\
		case E_DEPRECATED:\
		case E_USER_DEPRECATED:\
			return true;' "${TMP}/lib/functions.php"

	if id "${WEB_USER}" >/dev/null 2>&1; then
		chown -R "${WEB_USER}:${WEB_GROUP}" "${TMP}"
		find "${TMP}" -type d -exec chmod 755 {} +
		find "${TMP}" -type f -exec chmod 644 {} +
	else
		echo "NOTICE: User ${WEB_USER} does not exist; the current permissions are maintained." >&2
	fi

	mkdir -p "$(dirname "${PKG_PATH}")"
	mv "${TMP}" "${PKG_PATH}"
fi

if [ ! -f "/etc/nginx/apps-available/pla1.conf" ]; then
	cat > "/etc/nginx/apps-available/pla1.conf" <<EOF
# Redirigim /pla1 a /pla1/ perquè les rutes relatives de PLA funcionin bé
location = /pla1 {
    return 301 \$scheme://\$http_host/pla1/;
}

location ^~ /pla1/ {
    alias /var/www/apps/pla1/htdocs/;
    index index.php;

    # Protegim fitxers ocults i directoris interns de PLA
    location ~ ^/pla1/(\.|config|lib|templates|hooks) {
        deny all;
    }

    # Executem els fitxers PHP dins de l'alias
    location ~ ^/pla1/(.+\.php)\$ {
        alias /var/www/apps/pla1/htdocs/\$1;
        fastcgi_pass unix:/var/run/php-fpm.sock;
        fastcgi_index index.php;
        include fastcgi_params;
        fastcgi_param SCRIPT_FILENAME \$request_filename;
        fastcgi_read_timeout 600s;
    }
}
EOF
	ln -sf /etc/nginx/apps-available/pla1.conf /etc/nginx/apps-enabled/pla1.conf
fi

if [ ! -f "${PKG_PATH}/config/config.php" ]; then
	cat > "${PKG_PATH}/config/config.php" <<EOF
<?php

// https://github.com/leenooks/phpLDAPadmin/blob/BRANCH-1.2/config/config.php.example

// Debug level (0 = disabled, 255 = all)
\$config->custom->debug['level'] = (int)${PLA_DEBUG_LEVEL:-0};
\$config->custom->debug['syslog'] = false;
\$config->custom->debug['file'] = 'php://stderr';

\$config->custom->session['blowfish'] = '${PLA_SESSION_BLOWFISH:-}' ?: hash('sha256', __FILE__ . php_uname());

\$config->custom->appearance['language'] = '${PLA_LANGUAGE:-auto}';

\$config->custom->jpeg['tmpdir'] = '${PLA_JPEG_TMPDIR:-}' ?: sys_get_temp_dir();

\$config->custom->session['timelimit'] = (int)${PLA_SESSION_TIMELIMIT:-300};
\$config->custom->appearance['timezone'] = '${TZ:-Europe/Madrid}';

\$config->custom->appearance['tree'] = 'AJAXTree';
\$config->custom->appearance['custom_templates_only'] = false;
\$config->custom->appearance['disable_default_template'] = false;
\$config->custom->appearance['hide_template_warning'] = true;
\$config->custom->appearance['minimalMode'] = false;

\$config->custom->appearance['tree_filter'] = '(objectclass=*)';
\$config->custom->appearance['tree_height'] = null;
\$config->custom->appearance['tree_width'] = null;
\$config->custom->appearance['tree_icons'] = 0;

\$config->custom->confirm['create'] = true;
\$config->custom->confirm['update'] = true;
\$config->custom->confirm['copy'] = true;

\$config->custom->appearance['friendly_attrs'] = array(
	'facsimileTelephoneNumber' => 'Fax',
	'gid'                      => 'Group',
	'mail'                     => 'Email',
	'telephoneNumber'          => 'Telephone',
	'uid'                      => 'User Name',
	'userPassword'             => 'Password'
);

\$servers = new Datastore();

\$base_db = '${LDAP_BASE_DN:-dc=example,dc=com}';

\$servers->newServer('ldap_pla');
\$servers->setValue('server', 'name', '${LDAP_NAME:-localhost}');
\$servers->setValue('server', 'host', '${LDAP_HOST:-ldap://localhost:389}');
\$servers->setValue('server', 'base', array(\$base_db));

// When 'host' includes the schema and port (ldap://...:389 or ldaps://...:636), 'port' should be set to 0
\$servers->setValue('server', 'port', (int)${LDAP_PORT:-0});
\$servers->setValue('server', 'tls', filter_var('${LDAP_TLS:-false}', FILTER_VALIDATE_BOOLEAN));

\$servers->setValue('login', 'auth_type', 'session');
\$servers->setValue('login', 'bind_dn_template', '${LDAP_BIND_DN_TEMPLATE:-}' ?: 'cn=%s,ou=people,' . \$base_db);
\$servers->setValue('login', 'fallback_dn', true);

\$servers->setValue('appearance', 'pla_password_hash', '${PLA_PASSWORD_HASH:-ssha}');
\$servers->setValue('appearance', 'show_create', true);
\$servers->setValue('appearance', 'open_tree', true);
\$servers->setValue('appearance', 'show_authz', true);

\$config->custom->session['reCAPTCHA-enable'] = filter_var('${RECAPTCHA_ENABLE:-false}', FILTER_VALIDATE_BOOLEAN);
\$config->custom->session['reCAPTCHA-key-site'] = '${RECAPTCHA_KEY_SITE:-<put-here-key-site>}';
\$config->custom->session['reCAPTCHA-key-server'] = '${RECAPTCHA_KEY_SERVER:-<put-here-key-server>}';
EOF

	if id "${WEB_USER}" >/dev/null 2>&1; then
		chown "${WEB_USER}:${WEB_GROUP}" "${PKG_PATH}/config/config.php"
		chmod 640 "${PKG_PATH}/config/config.php"
	else
		echo "NOTICE: User ${WEB_USER} does not exist; the current permissions are maintained." >&2
	fi
fi