#!/usr/bin/env sh

set -eux

PKG_USER="leenooks"
PKG_NAME="phpLDAPadmin"
PKG_BRANCH="BRANCH-1.2"
PKG_URL="https://github.com/${PKG_USER}/${PKG_NAME}/archive/refs/heads/${PKG_BRANCH}.tar.gz"

#PKG_PATH="./Web"
PKG_PATH="/share/CACHEDEV1_DATA/Web"
OLD_DIR="${PKG_NAME}-${PKG_BRANCH}"
NEW_DIR="pla1"

if [ ! -d "${PKG_PATH}/${NEW_DIR}" ]; then
	mkdir -p "${PKG_PATH}"
	curl -fsSL "${PKG_URL}" | tar -C "${PKG_PATH}" -zxpf -

	mv "${PKG_PATH}/${OLD_DIR}" "${PKG_PATH}/${NEW_DIR}"
	PKG_PATH="${PKG_PATH}/${NEW_DIR}"

	sed -i 's/1\.2\.6\.6/1.2.6.7/' "${PKG_PATH}/VERSION"

	sed -i '161i\
\
		case E_DEPRECATED:\
		case E_USER_DEPRECATED:\
			return true;' "${PKG_PATH}/lib/functions.php"
fi