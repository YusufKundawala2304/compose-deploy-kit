#!/bin/sh
# Updates the app: back up, pull, rebuild, check. If the new version does not answer,
# the previous image is started again.
#
#   sh deploy/deploy.sh
#
# Everything runs inside main(), so the shell has read the whole script before
# git pull can replace this file.
set -eu

main() {
  cd "$(dirname "$0")/.."
  . deploy/lib.sh

  echo "==> 1/4 Back up"
  if [ -n "$(docker compose ps -q --status running db)" ]; then
    sh deploy/backup.sh
  else
    echo "    The database is not running yet, so there is nothing to back up."
  fi

  echo "==> 2/4 Pull"
  before=$(git rev-parse --short HEAD)
  git pull -q --ff-only
  after=$(git rev-parse --short HEAD)
  echo "    $before to $after"

  echo "==> 3/4 Rebuild"
  rollback=no
  if docker image inspect "$IMAGE" > /dev/null 2>&1; then
    docker tag "$IMAGE" "$PREVIOUS"
    rollback=yes
  fi
  docker compose build -q app
  docker compose up -d app

  echo "==> 4/4 Check"
  if healthy; then
    # Only this project's old images. Other projects on the server are left alone.
    docker image prune -f --filter "label=com.docker.compose.project=$PROJECT" > /dev/null
    echo "OK: $after is live."
    return 0
  fi

  echo "The new version did not answer. Its last log lines:" >&2
  docker compose logs app --tail 30 >&2
  [ "$rollback" = yes ] || fail "there is no previous version to go back to."

  echo "==> Going back to the previous version" >&2
  docker tag "$PREVIOUS" "$IMAGE"
  docker compose up -d --no-build app
  healthy || fail "the previous version does not answer either. Check the logs."
  fail "$after failed its check, so the previous version is running again. The database was not changed back."
}

main
