#!/usr/bin/env sh

#set -eux
set -x

WEB_USER="www-data"
WEB_GROUP="www-data"

PKG_USER="prasathmani"
PKG_NAME="tinyfilemanager"
PKG_URL="https://github.com/${PKG_USER}/${PKG_NAME}/raw/master/tinyfilemanager.php"

PKG_PATH="/var/www/html/tfm.php"

# https://tinyfilemanager.github.io/#installation

if [ ! -f "${PKG_PATH}" ]; then
	curl -fsSL -o "${PKG_PATH}" "${PKG_URL}"

	if id "${WEB_USER}" >/dev/null 2>&1; then
		chown -R "${WEB_USER}:${WEB_GROUP}" "${PKG_PATH}"
		chmod 644 "${PKG_PATH}"
	else
		echo "NOTICE: User ${WEB_USER} does not exist; the current permissions are maintained." >&2
	fi
fi