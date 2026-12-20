
# Imatges Docker PHP Multi-Arquitectura

Contenidors PHP personalitzats per a arquitectures `amd64` i `arm64`, generats des d'un únic `Dockerfile` unificat sobre **Debian** (Bookworm i Trixie) i **Alpine Linux**. Inclouen les variants `apache`, `fpm` i una versió combinada **Nginx + PHP-FPM** connectada per *socket* UNIX.

## Novetats principals

- **Fitxer únic:** Un sol `Dockerfile` gestiona totes les distribucions i variants mitjançant arguments de construcció (`PHP_VERSION`, `PHP_VARIANT`, `OS_VERSION` i `INSTALL_NGINX`).
- **Stack web tot-en-un:** La variant Alpine amb Nginx integrat arrenca PHP-FPM en segon pla i serveix peticions pel *socket* `/var/run/php-fpm.sock`, ideal per a sistemes amb poca memòria.
- **Suport PHP 8.2 a 8.4+:** Instal·la les extensions natives o via PECL segons la versió de PHP, incloent-hi la compilació de `c-client` per a IMAP a Debian Trixie.
- **Gestió d'usuaris:** L'script d'entrada adapta dinàmicament l'UID i GID de `www-data` amb `PUID` i `PGID`.

## Extensions i utilitats

- **Extensions PHP:** `ldap`, `imap`, `gd`, `intl`, `mbstring`, `zip`, `gmp`, `bcmath`, `bz2`, `exif`, `gettext`, `mysqli`, `pdo_mysql`, `pdo_pgsql`, `opcache`, `xsl`, `pcntl`, `sockets` i mòduls IPC.
- **Mòduls PECL:** `apcu`, `igbinary`, `imagick`, `memcached`, `msgpack`, `redis` i `xdebug`.
- **Eines CLI:** Clients LDAP (`ldapsearch`, `ldapmodify`, etc.) i `ghostscript` per a tractament de PDF.

## Configuració mitjançant entorn

- `PUID` i `PGID` (per defecte `33`): Identificadors de l'usuari `www-data`.
- `MEMORY_LIMIT` (per defecte `512M`) i `OPCACHE_MEMORY` (per defecte `128`): Límits de memòria de PHP i OPcache (recomanat baixar-ho a `96M` i `32` en NAS d'1 GB).
- `UPLOAD_LIMIT` (`2048K`), `MAX_EXECUTION_TIME` (`600`) i `TZ` (`Europe/Madrid`).

## Exemple de desplegament (Nginx + PHP-FPM)

```yaml
services:
  web:
    image: ghcr.io/carlesbarreda/php:8.3-nginx-fpm-alpine-latest
    ports:
      - "80:80"
    environment:
      PUID: "1000"
      PGID: "1000"
      MEMORY_LIMIT: "96M"
      OPCACHE_MEMORY: "32"
```

Utilitza el codi amb precaució.

## Notes per a phpLDAPadmin 1.2.6.7

- **PHP 8.4 o superior:** Cal afegir `case E_DEPRECATED: case E_USER_DEPRECATED: return true;` dins la funció `app_error_handler` de `lib/functions.php` perquè no aturi l'execució amb l'avís de `xml_set_object()`.
- **Certificats autosignats:** La imatge exigeix verificació TLS per defecte (`TLS_REQCERT demand`); si fas servir certificats propis, munta la teva CA o canvia-ho a `TLS_REQCERT allow`.

## Llicència

Distribuït sota llicència MIT.