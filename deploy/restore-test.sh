#!/bin/sh
# Proves that the newest backup can be restored, using a throwaway database.
# The live database is not touched.
#
#   sh deploy/restore-test.sh
set -eu
cd "$(dirname "$0")/.."
. deploy/lib.sh

# Backup names hold only letters, digits, dots and dashes, and sort by date.
newest=$(find "$BACKUP_DIR" -name 'db-*.dump' 2>/dev/null | sort | tail -n 1)
[ -n "$newest" ] || fail "no backup found in $BACKUP_DIR"

in_db() { docker compose exec -T db sh -c "$1"; }
cleanup() { in_db 'dropdb -U "$POSTGRES_USER" --if-exists restore_test' > /dev/null 2>&1 || true; }
trap cleanup EXIT

cleanup
in_db 'createdb -U "$POSTGRES_USER" restore_test'
in_db 'pg_restore -U "$POSTGRES_USER" -d restore_test --no-owner --exit-on-error' < "$newest"
tables=$(in_db "psql -U \"\$POSTGRES_USER\" -d restore_test -Atc \"select count(*) from information_schema.tables where table_schema = 'public'\"" | tr -d '\r')
[ "$tables" -gt 0 ] || fail "the backup restored, but it holds no tables"
echo "OK: $newest restores cleanly ($tables tables)."
