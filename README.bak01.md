# Multi-Architecture PHP Docker Images

Imatges Docker personalitzades i multi-arquitectura (`linux/amd64` i `linux/arm64/v8`) basades en les imatges oficials de **PHP** sobre **Debian** (`bookworm` i `trixie`), preparades per a les variants **`apache`**, **`fpm`** i **`cli`**.

Dissenyades per oferir un entorn complet amb les extensions PHP més habituals precompilades, eines d'administració LDAP per línia de comandes, configuració de seguretat endurida i adaptació dinàmica d'UID/GID per a servidors i sistemes NAS (com QNAP o Synology).

---

## Característiques principals

* **Multi-arquitectura nativa:** Compatibles amb sistemes x86_64 (`amd64`) i ARM de 64 bits (`arm64/v8`).
* **Suport unificat Bookworm i Trixie:** Detecta automàticament la versió de Debian per instal·lar o compilar les dependències necessàries (incloent-hi la compilació manual de la llibreria `uw-imap` / `c-client` a Debian Trixie).
* **Gestió dinàmica d'usuari (`PUID` / `PGID`):** Ajusta en temps d'execució l'UID i GID de l'usuari `www-data` per evitar problemes de permisos amb volums muntats des de l'amfitrió.
* **Configuració PHP flexible:** Paràmetres clau (`MEMORY_LIMIT`, `OPCACHE_MEMORY`, `UPLOAD_LIMIT`, `MAX_EXECUTION_TIME`, `TZ`) configurables mitjançant variables d'entorn sense necessitat de reconstruir la imatge.
* **Seguretat i rendiment:** Cookies estrictes (`HttpOnly` i `use_strict_mode`), `allow_url_fopen` desactivat, registre d'errors dirigit a `stderr` i mòduls `rewrite` i `ssl` activats a la variant Apache.

---

## Extensions i eines incloses

### Extensions de PHP
* **Base / Core:** `bcmath`, `bz2`, `calendar`, `exif`, `gd` (amb suport FreeType, JPEG, PNG, WebP i XPM), `gettext`, `gmp`, `imap` (amb SSL i Kerberos), `intl`, `ldap`, `mbstring`, `mysqli`, `opcache`, `pcntl`, `pdo_mysql`, `pdo_pgsql`, `shmop`, `sockets`, `sysvmsg`, `sysvsem`, `sysvshm`, `xsl`, `zip`.
* **PECL:** `apcu`, `igbinary`, `imagick`, `memcached`, `msgpack`, `redis`, `xdebug` (segons compatibilitat de versió).

### Eines del sistema
* **`ldap-utils`:** Eines CLI per a l'administració i consulta de directoris (`ldapsearch`, `ldapadd`, `ldapmodify`, `ldapdelete`, etc.).
* **`ghostscript`:** Suport per a la renderització i previsualització de documents PDF (especialment útil amb `imagick`).

---

## Variables d'entorn disponibles

| Variable | Valor per defecte | Descripció |
| :--- | :--- | :--- |
| `PUID` | `33` | UID assignat a l'usuari `www-data` en arrencar el contenidor. |
| `PGID` | `33` | GID assignat al grup `www-data` en arrencar el contenidor. |
| `TZ` | `Europe/Madrid` | Zona horària del sistema operatiu (Debian) i de PHP (`date.timezone`). |
| `MEMORY_LIMIT` | `512M` | Límit màxim de memòria per petició PHP (`memory_limit`). |
| `OPCACHE_MEMORY` | `128` | Memòria assignada a OPcache en MB (`opcache.memory_consumption`). |
| `UPLOAD_LIMIT` | `2048K` | Mida màxima de pujada de fitxers (`upload_max_filesize` i `post_max_size`). |
| `MAX_EXECUTION_TIME` | `600` | Temps màxim d'execució d'un script en segons (`max_execution_time`). |

---

## Exemple d'ús (`docker-compose.yml`)

Exemple d'implementació optimitzada per a un entorn amb recursos limitats (com un NAS ARM64 amb 1 GB de RAM) amb suport HTTPS i gestió de permisos:

```yaml
services:
  php-apache:
    image: ghcr.io/carlesbarreda/php:8.4-apache-trixie-latest
    container_name: php-apache
    hostname: php-apache
    restart: unless-stopped
    ports:
      - "80:80"
      - "443:443"
    environment:
      PUID: "1000"
      PGID: "1000"
      TZ: "Europe/Madrid"
      MEMORY_LIMIT: "128M"
      OPCACHE_MEMORY: "64"
    volumes:
      - ./html:/var/www/html
      - ./config/servername.conf:/etc/apache2/conf-enabled/servername.conf:ro
      - ./config/mpm_prefork.conf:/etc/apache2/mods-enabled/mpm_prefork.conf:ro
      - ./config/default-ssl.conf:/etc/apache2/sites-enabled/default-ssl.conf:ro
      - ./ssl:/etc/apache2/ssl:ro
    logging:
      driver: "json-file"
      options:
        max-size: "10m"
        max-file: "3"
```

---

## Construcció manual (`docker build`)

Pots construir qualsevol combinació de versió de PHP, variant i distribució Debian utilitzant els arguments de construcció (`--build-arg`):

```bash
docker build \
  --build-arg PHP_VERSION=8.4 \
  --build-arg PHP_VARIANT=apache \
  --build-arg DEBIAN_VERSION=trixie \
  -t php-custom:8.4-apache-trixie .
```

---

## Compatibilitat amb phpLDAPadmin 1.2.6.7

Aquesta imatge inclou les extensions (`ldap`, `xml`, `mbstring`, `gettext`) i la configuració de `php.ini` necessàries per executar **phpLDAPadmin 1.2.6.7**.

### Nota per a PHP 8.4 o superior
phpLDAPadmin 1.2.6.7 utilitza un gestor d'errors propi (`app_error_handler`) que interromp l'execució si rep un avís d'obsolescència (`E_DEPRECATED`, codi `8192`) com el de `xml_set_object()` introduït a PHP 8.4.

Per executar-lo sobre imatges **PHP 8.4+**, afegeix els casos `E_DEPRECATED` i `E_USER_DEPRECATED` al `switch ($errno)` de la funció `app_error_handler` dins de `lib/functions.php`:

```php
case E_DEPRECATED:
case E_USER_DEPRECATED:
    return true;
```

### Certificats TLS / LDAPS autosignats
Per seguretat, la imatge configura `TLS_REQCERT demand` a `/etc/ldap/ldap.conf`. Si et connectes a un servidor LDAPS o StartTLS amb certificat autosignat:
* Munta el certificat de la teva CA dins de `/usr/local/share/ca-certificates/` i executa `update-ca-certificates`, o bé
* Munta un fitxer `/etc/ldap/ldap.conf` personalitzat amb `TLS_REQCERT allow`.

---

## Llicència

Aquest projecte es distribueix sota la llicència **MIT**. Consulta el fitxer `LICENSE` per a més detalls.
