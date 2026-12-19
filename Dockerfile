FROM php:8.2-apache

# Dépendances système + extensions PHP (Doctrine, Intl, Dompdf, Zip)
RUN apt-get update && apt-get install -y \
    git unzip libicu-dev libzip-dev libpng-dev libjpeg-dev libfreetype6-dev \
    default-mysql-client \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install -j$(nproc) pdo_mysql intl zip opcache gd \
    && a2enmod rewrite headers \
    && rm -rf /var/lib/apt/lists/*

# Pointer Apache vers /public
ENV APACHE_DOCUMENT_ROOT=/var/www/html/public
RUN sed -ri -e 's!/var/www/html!${APACHE_DOCUMENT_ROOT}!g' /etc/apache2/sites-available/*.conf \
    && sed -ri -e 's!/var/www/!${APACHE_DOCUMENT_ROOT}!g' /etc/apache2/apache2.conf /etc/apache2/conf-available/*.conf \
    && printf '<Directory /var/www/html/public>\n    AllowOverride All\n    Require all granted\n</Directory>\n' \
       > /etc/apache2/conf-available/symfony.conf \
    && a2enconf symfony

# Installer Composer
COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

WORKDIR /var/www/html

# Copier d'abord composer.json/lock pour profiter du cache Docker
COPY composer.json composer.lock symfony.lock ./
ENV COMPOSER_ALLOW_SUPERUSER=1
RUN composer install --no-dev --no-scripts --prefer-dist --no-interaction

# Copier le reste du code
COPY . .

# Compilation de l'autoloader et des assets Symfony (AssetMapper)
ENV APP_ENV=prod
RUN composer dump-autoload --optimize --no-dev --classmap-authoritative \
    && php bin/console importmap:install --no-interaction || true \
    && php bin/console asset-map:compile \
    && php bin/console cache:warmup --env=prod \
    && chown -R www-data:www-data var public

# Script de démarrage (migrations + lancement Apache)
COPY docker/entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

EXPOSE 80
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
