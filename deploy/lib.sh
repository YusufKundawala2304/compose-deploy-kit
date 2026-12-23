# Shared by the scripts in this folder. Settings come from .env in the project root.
# shellcheck shell=sh disable=SC2034

setting() { # setting NAME DEFAULT
  value=$(sed -n "s/^$1=//p" .env 2>/dev/null | tail -n 1 | tr -d '\r')
  printf '%s' "${value:-$2}"
}

fail() { echo "STOPPED: $*" >&2; exit 1; }

[ -f .env ] || fail "no .env here. Copy .env.example to .env and fill it in."

PROJECT=$(setting COMPOSE_PROJECT_NAME "")
[ -n "$PROJECT" ] || fail "set COMPOSE_PROJECT_NAME in .env"
APP_PORT=$(setting APP_PORT 3000)
HEALTH_PATH=$(setting HEALTH_PATH /health)
HEALTH_TRIES=$(setting HEALTH_TRIES 60)
KEEP_DAYS=$(setting KEEP_DAYS 14)
BACKUP_DIR=$(setting BACKUP_DIR "$HOME/backups/$PROJECT")
IMAGE="$PROJECT-app:latest" PREVIOUS="$PROJECT-app:previous"

healthy() { # waits until the app answers 200
  tries=0
  until [ "$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 "http://127.0.0.1:$APP_PORT$HEALTH_PATH")" = "200" ]; do
    tries=$((tries + 1))
    [ "$tries" -lt "$HEALTH_TRIES" ] || return 1
    sleep 2
  done
}
