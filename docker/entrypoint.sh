#!/bin/sh
set -e

# Attendre que MariaDB soit prêt
if [ -n "$DATABASE_URL" ]; then
  echo "Attente de MariaDB..."
  until php bin/console dbal:run-sql "SELECT 1" >/dev/null 2>&1; do
    sleep 2
  done

  echo "Exécution des migrations Doctrine..."
  php bin/console doctrine:migrations:migrate --no-interaction --allow-no-migration
fi

# Droits sur var/ (cache et logs)
chown -R www-data:www-data /var/www/html/var

exec apache2-foreground
