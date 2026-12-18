FROM dunglas/frankenphp:1-php8.6

# Refuse to build against an insecure PHP version
RUN php -r 'exit(version_compare(PHP_VERSION, "8.6.1", ">=") ? 0 : 1);' \
    || (echo "PHP $(php -r 'echo PHP_VERSION;') is too old, need >= 8.6.1" && exit 1)

# System Setup
# PHP 8.6 images ship without PECL, so use the PIE/Packagist-based successor of the bundled installer
COPY --from=ghcr.io/mlocati/install-php-extensions:0.12 /usr/bin/install-php-extensions /usr/local/bin/
RUN install-php-extensions mbstring mongodb zip

ARG USER=mclogs
RUN useradd ${USER} && \
    setcap CAP_NET_BIND_SERVICE=+eip /usr/local/bin/frankenphp

COPY --from=composer/composer:2-bin /composer /usr/bin/composer

WORKDIR /app

# Dependencies (Cached)
COPY composer.json composer.lock ./

RUN --mount=type=cache,target=/tmp/cache/composer \
    COMPOSER_CACHE_DIR=/tmp/cache/composer \
    composer install --no-dev --no-interaction --no-scripts --no-autoloader --prefer-dist --ignore-platform-req=ext-frankenphp

# Application Setup
COPY docker/Caddyfile /etc/frankenphp/Caddyfile
COPY docker/mclogs.ini /usr/local/etc/php/conf.d/mclogs.ini

COPY . .

RUN composer dump-autoload --optimize --no-dev --classmap-authoritative
RUN php build.php

# Permissions & Runtime
RUN chown -R ${USER}:${USER} /config/caddy /data/caddy /app

USER ${USER}

EXPOSE 80
EXPOSE 443
EXPOSE 443/udp

VOLUME ["/data"]