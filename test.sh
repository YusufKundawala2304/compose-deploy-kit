#!/bin/sh
# Tests the whole cycle with real containers: first deploy, update, backup, restore,
# and a broken release that must roll back. Uses its own temporary folder and project name.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
project="deploykit-test-$$"
port=${TEST_PORT:-3987}

finish() {
  code=$?
  (cd "$work/server" 2>/dev/null && docker compose down -v --remove-orphans > /dev/null 2>&1) || true
  docker image rm -f "$project-app:latest" "$project-app:previous" > /dev/null 2>&1 || true
  rm -rf "$work"
  [ "$code" = 0 ] && echo "ALL PASSED" || echo "FAILED"
  exit "$code"
}
trap finish EXIT

same() { [ "$2" = "$3" ] || { echo "not ok: $1 (wanted '$2', got '$3')"; exit 1; }; echo "ok: $1"; }
visit() { curl -s "http://127.0.0.1:$port/"; }
release() { git -C "$work/dev" -c user.name=test -c user.email=test@example.test commit -qam "$1" && git -C "$work/dev" push -q; }

# A "GitHub", a developer's copy and a server's copy, all in the temporary folder.
git init -q --bare -b main "$work/origin.git"
git clone -q "$work/origin.git" "$work/dev" 2> /dev/null
cp -R "$here/." "$work/dev/" 2> /dev/null || true
rm -rf "$work/dev/.git" "$work/dev/.env"
git -C "$work/dev" init -q -b main
git -C "$work/dev" remote add origin "$work/origin.git"
git -C "$work/dev" add -A
git -C "$work/dev" -c user.name=test -c user.email=test@example.test commit -qm "first"
git -C "$work/dev" push -q -u origin main
git clone -q "$work/origin.git" "$work/server"

cd "$work/server"
cat > .env <<ENV
COMPOSE_PROJECT_NAME=$project
APP_PORT=$port
POSTGRES_PASSWORD=$(openssl rand -hex 12)
HEALTH_TRIES=6
BACKUP_DIR=$work/backups
ENV

sh deploy/deploy.sh
same "first deploy answers" "Visits: 1" "$(visit)"
docker compose exec -T app sh -c 'echo plan > uploads/plan.txt'

sed -i 's/Visits: /Total visits: /' "$work/dev/example/server.js"
release "new wording"
sh deploy/deploy.sh
same "update is live and the data is kept" "Total visits: 2" "$(visit)"
same "the update took one database backup" 1 "$(find "$work/backups" -name 'db-*.dump' | wc -l | tr -d ' ')"
same "uploaded files are in the backup" "./plan.txt" "$(cat "$work"/backups/uploads-*.tar.gz | tar -tzf - | grep plan)"

sh deploy/restore-test.sh
same "restore test cleans up after itself" 0 "$(docker compose exec -T db psql -U app -d app -Atc "select count(*) from pg_database where datname = 'restore_test'" | tr -d '\r')"

echo 'process.exit(1);' > "$work/dev/example/server.js"
release "broken release"
if sh deploy/deploy.sh; then echo "not ok: a broken release was reported as fine"; exit 1; fi
same "broken release rolled back, data kept" "Total visits: 3" "$(visit)"
