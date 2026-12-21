# Multi-Architecture PHP Docker Images

Imatges Docker personalitzades basades en les imatges oficials de PHP, construïdes amb un **Dockerfile unificat** per a Debian Bookworm, Debian Trixie i Alpine Linux. El workflow actual publica variants Apache, FPM i una variant **Nginx + PHP-FPM sobre Alpine**. El Dockerfile també admet la base CLI, encara que no està activada a la matriu actual.

## Estat i compatibilitat

- **Arquitectures publicades pel workflow actual:** `linux/amd64`, `linux/arm64/v8`.
- **Versions activades a `build.yml`:** PHP 8.3. Les altres combinacions comentades no es publiquen automàticament.
- **Variants actives:** `apache-bookworm`, `apache-trixie`, `fpm-bookworm`, `fpm-trixie`, `fpm-alpine` i `nginx` (PHP-FPM + Nginx sobre Alpine).
- **IMAP:** es compila des de les fonts de PHP quan està inclòs, o des de PECL en versions que ja no el distribueixen. A Debian Trixie es compila prèviament UW c-client. La compatibilitat efectiva depèn de la versió i de l'èxit de la compilació.

> **Advertiment:** el suport de Nginx només està pensat per a PHP-FPM sobre Alpine. No s'ha d'activar `WITH_NGINX=true` en altres combinacions. L'entrypoint actual inicia PHP-FPM en segon pla, sense supervisar-lo: si PHP-FPM falla, Nginx pot continuar actiu.

## Noms i etiquetes

Les imatges es publiquen a Docker Hub (`carlesbarreda/php`) i GHCR (`ghcr.io/carlesbarreda/php`).

Per a cada combinació activa es generen dues etiquetes:

- `<major.minor>-<tag_variant>-latest`, que es pot actualitzar.
- `<major.minor.patch>-<tag_variant>-<github_run_id>`, que identifica una compilació concreta.

Exemples de format:

```text
carlesbarreda/php:8.3-apache-trixie-latest
carlesbarreda/php:8.3-fpm-alpine-latest
carlesbarreda/php:8.3-nginx-latest
ghcr.io/carlesbarreda/php:8.3-nginx-latest
```

Els exemples mostren el format de les etiquetes, no garanteixen la disponibilitat actual de cada imatge.

## Extensions PHP

**Extensions compilades des de PHP:** `bz2`, `bcmath`, `calendar`, `exif`, `gd` (FreeType, JPEG, WebP, XPM), `gettext`, `gmp`, `intl`, `ldap`, `mbstring`, `mysqli`, `pcntl`, `pdo_mysql`, `pdo_pgsql`, `shmop`, `sockets`, `sysvmsg`, `sysvsem`, `sysvshm`, `xsl`, `zip`, `imap`.

**PECL:** `apcu`, `imagick`, `igbinary`, `msgpack`, `redis`, `memcached` i `xdebug` (aquest últim és opcional si la instal·lació falla).

`opcache` s'habilita si està disponible. Verifica les extensions reals amb `php -m` a cada imatge publicada.

## Eines del sistema

- Debian: `ghostscript`, `libldap-common`, `ldap-utils`.
- Alpine: `ghostscript`, `imagemagick`, `openldap-clients`, `tzdata` i altres biblioteques necessàries.
- La variant Nginx instal·la `nginx` i configura un servidor HTTP al port 80 que comunica amb PHP-FPM mitjançant el socket `/var/run/php-fpm.sock`.

## Variables d'entorn

| Variable | Valor predeterminat | Ús |
|---|---|---|
| `PUID` | `33` (script actual) | UID de `www-data` a l'arrencada. **A Alpine cal revisar-lo**, perquè l'UID habitual és 82. |
| `PGID` | `33` (script actual) | GID de `www-data`; mateixa precaució per Alpine. |
| `TZ` | `Europe/Madrid` | Zona horària. |
| `MEMORY_LIMIT` | `512M` | `memory_limit` de PHP. |
| `OPCACHE_MEMORY` | `128` | Memòria d'OPcache en MB. |
| `UPLOAD_LIMIT` | `2048K` | Límit de pujada i `post_max_size`. |
| `MAX_EXECUTION_TIME` | `600` | Temps màxim d'execució en segons. |

Els fitxers INI fan referència a les variables d'entorn. Confirma'n els valors efectius amb `php -i`.

## Exemple amb Apache

```yaml
services:
  php:
    image: ghcr.io/carlesbarreda/php:8.3-apache-trixie-latest
    restart: unless-stopped
    ports:
      - "8080:80"
    environment:
      PUID: "1000"
      PGID: "1000"
      TZ: Europe/Madrid
      MEMORY_LIMIT: 256M
    volumes:
      - ./html:/var/www/html
```

Substitueix `PUID` i `PGID` pels identificadors del teu sistema i comprova els permisos dels volums. L'entrypoint no fa un `chown` recursiu de `/var/www/html`.

## Exemple amb Nginx + PHP-FPM (Alpine)

```yaml
services:
  php-nginx:
    image: ghcr.io/carlesbarreda/php:8.3-nginx-latest
    restart: unless-stopped
    ports:
      - "8080:80"
    environment:
      PUID: "82"
      PGID: "82"
    volumes:
      - ./html:/var/www/html
```

Nginx escolta al port 80; PHP-FPM utilitza un socket Unix. Aquesta variant no substitueix les directives `.htaccess` d'Apache. **Pendent de millora:** supervisió i aturada conjunta dels processos.

## Construcció local

```sh
docker build -f Dockerfile \
  --build-arg PHP_VERSION=8.3 \
  --build-arg PHP_VARIANT=apache \
  --build-arg OS_VARIANT=trixie \
  --build-arg WITH_NGINX=false \
  -t php-local:8.3-apache-trixie .
```

Per a Nginx sobre Alpine, utilitza `PHP_VARIANT=fpm`, `OS_VARIANT=alpine` i `WITH_NGINX=true`.

## GitHub Actions

El workflow `.github/workflows/build.yml` s'executa manualment, setmanalment o en modificar el Dockerfile, l'entrypoint o el mateix workflow a `main`. Utilitza `DOCKER_USERNAME` (variable) i `DOCKER_TOKEN` (secret) per a Docker Hub, i `GITHUB_TOKEN` per a GHCR.

La matriu actual només activa PHP 8.3; per publicar altres versions, habilita explícitament les entrades corresponents. El pas de detecció de versió consulta la imatge oficial de PHP abans de construir.

## Consideracions

- A Trixie, la compilació d'UW c-client depèn de fonts antigues; convé fixar i verificar els artefactes descarregats.
- El Dockerfile actual no incorpora supervisió dels dos processos a la variant Nginx.
- El `PUID`/`PGID` predeterminat s'ha d'adaptar a Alpine.
- La configuració LDAP usa `TLS_REQCERT demand`; cal una CA de confiança per als certificats propis.
- Per a phpLDAPadmin 1.2.6.7, PHP 8.4+ pot requerir pedaços de compatibilitat, especialment per `xml_set_object()`.
- No eliminis manifests sense etiqueta de GHCR sense verificar que no formen part d'imatges multi-arquitectura.

## Llicència

Aquest projecte es distribueix sota la llicència **MIT**. Consulta el fitxer `LICENSE` per a més detalls. Els components de tercers mantenen les seves pròpies llicències.


--

root@php-nginx:/var/www/html# . /etc/os-release
root@php-nginx:/var/www/html# echo $PRETTY_NAME
Debian GNU/Linux 12 (bookworm)

root@php-nginx:/var/www/html# find /etc/nginx/ -type d
/etc/nginx/
/etc/nginx/conf.d
/etc/nginx/modules-available
/etc/nginx/modules-enabled
/etc/nginx/sites-available
/etc/nginx/sites-enabled
/etc/nginx/snippets
/etc/nginx/ssl

root@php-nginx:/var/www/html# find /etc/nginx/ -type f
/etc/nginx/fastcgi.conf
/etc/nginx/fastcgi_params
/etc/nginx/koi-utf
/etc/nginx/koi-win
/etc/nginx/mime.types
/etc/nginx/nginx.conf
/etc/nginx/proxy_params
/etc/nginx/scgi_params
/etc/nginx/sites-available/default
/etc/nginx/sites-available/default.conf
/etc/nginx/snippets/fastcgi-php.conf
/etc/nginx/snippets/snakeoil.conf
/etc/nginx/uwsgi_params
/etc/nginx/win-utf
/etc/nginx/ssl/privkey.pem
/etc/nginx/ssl/fullchain.pem

. /etc/os-release
cp -prav /etc/nginx /var/www/html/nginx-${VERSION_CODENAME}

--

root@php-nginx:/var/www/html# . /etc/os-release
root@php-nginx:/var/www/html# echo $PRETTY_NAME
Debian GNU/Linux 13 (trixie)

root@php-nginx:/var/www/html# find /etc/nginx/ -type d
/etc/nginx/
/etc/nginx/conf.d
/etc/nginx/modules-available
/etc/nginx/modules-enabled
/etc/nginx/sites-available
/etc/nginx/sites-enabled
/etc/nginx/snippets
/etc/nginx/ssl

root@php-nginx:/var/www/html# find /etc/nginx/ -type f
/etc/nginx/fastcgi.conf
/etc/nginx/fastcgi_params
/etc/nginx/koi-utf
/etc/nginx/koi-win
/etc/nginx/mime.types
/etc/nginx/nginx.conf
/etc/nginx/proxy_params
/etc/nginx/scgi_params
/etc/nginx/sites-available/default
/etc/nginx/sites-available/default.conf
/etc/nginx/snippets/fastcgi-php.conf
/etc/nginx/snippets/snakeoil.conf
/etc/nginx/uwsgi_params
/etc/nginx/win-utf
/etc/nginx/ssl/privkey.pem
/etc/nginx/ssl/fullchain.pem

. /etc/os-release
cp -prav /etc/nginx /var/www/html/nginx-${VERSION_CODENAME}

--

root@php-nginx:/var/www/html# . /etc/os-release
root@php-nginx:/var/www/html# echo $PRETTY_NAME
Alpine Linux v3.25

php-nginx:/var/www/html# find /etc/nginx/ -type d
/etc/nginx/
/etc/nginx/http.d
/etc/nginx/modules
/etc/nginx/ssl

php-nginx:/var/www/html# find /etc/nginx/ -type f
/etc/nginx/fastcgi.conf
/etc/nginx/fastcgi_params
/etc/nginx/http.d/default.conf
/etc/nginx/mime.types
/etc/nginx/nginx.conf
/etc/nginx/scgi_params
/etc/nginx/uwsgi_params
/etc/nginx/ssl/privkey.pem
/etc/nginx/ssl/fullchain.pem

. /etc/os-release
cp -prav /etc/nginx /var/www/html/nginx-${ID}

