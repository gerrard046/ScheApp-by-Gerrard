# ============================================================
# ScheApp — image production untuk hosting container
# (Render/Railway/Koyeb/apa pun yang menjalankan Dockerfile)
#
# PHP 8.3 + Apache, docroot diarahkan ke /public.
# Saat start: jalankan migrasi lalu nyalakan Apache di $PORT
# (Render menyuntik PORT; default 80 untuk lokal).
# ============================================================
FROM php:8.3-apache

# Ekstensi yang dibutuhkan: pgsql (Neon), mysql (opsional),
# gd+zip (dompdf/export PDF), serta unzip untuk composer.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        git unzip libpq-dev libzip-dev libpng-dev libjpeg-dev libfreetype6-dev \
    && docker-php-ext-configure gd --with-freetype --with-jpeg \
    && docker-php-ext-install pdo_pgsql pdo_mysql zip gd \
    && a2enmod rewrite headers \
    && rm -rf /var/lib/apt/lists/*

# Arahkan Apache ke folder public/ Laravel
ENV APACHE_DOCUMENT_ROOT=/var/www/html/public
RUN sed -ri -e 's!/var/www/html!${APACHE_DOCUMENT_ROOT}!g' \
        /etc/apache2/sites-available/*.conf /etc/apache2/apache2.conf /etc/apache2/conf-available/*.conf

COPY --from=composer:2 /usr/bin/composer /usr/bin/composer

WORKDIR /var/www/html

# Layer caching: dependensi dulu, baru source code
COPY composer.json composer.lock ./
RUN composer install --no-dev --no-scripts --no-autoloader --no-interaction --prefer-dist

COPY . .
RUN composer dump-autoload --optimize --no-dev \
    && php artisan package:discover --ansi \
    && chown -R www-data:www-data storage bootstrap/cache

# Start: sesuaikan port Apache dengan $PORT, migrasi DB, jalankan server
CMD ["bash", "-c", "\
    sed -ri \"s/Listen 80/Listen ${PORT:-80}/\" /etc/apache2/ports.conf && \
    sed -ri \"s/:80>/:${PORT:-80}>/\" /etc/apache2/sites-available/000-default.conf && \
    php artisan storage:link || true && \
    php artisan migrate --force && \
    apache2-foreground"]
