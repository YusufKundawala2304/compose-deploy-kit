#!/bin/sh
# Backs up the database and the uploaded files, and keeps KEEP_DAYS days of copies.
#
#   sh deploy/backup.sh
set -eu
umask 077
cd "$(dirname "$0")/.."
. deploy/lib.sh

stamp=$(date +%Y%m%d-%H%M%S)
db="$BACKUP_DIR/db-$stamp.dump"
files="$BACKUP_DIR/uploads-$stamp.tar.gz"
mkdir -p "$BACKUP_DIR"

# Write to .part first, so an interrupted backup is never mistaken for a good one.
docker compose exec -T db sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" -Fc' > "$db.part"
docker compose exec -T db pg_restore --list < "$db.part" > /dev/null || fail "the database backup cannot be read"
mv "$db.part" "$db"

docker compose run --rm -T --no-deps --entrypoint tar app -czf - -C /app/uploads . > "$files.part"
mv "$files.part" "$files"

find "$BACKUP_DIR" -type f \( -name 'db-*' -o -name 'uploads-*' \) -mtime +"$KEEP_DAYS" -delete
echo "Backup ready: $db"
