#!/usr/bin/env bash
# Gets a branch and (re)starts the server with it.
# Usage: sudo /opt/trakfin/deploy/deploy.sh [branch]
set -euo pipefail

cd /opt/trakfin
branch=${1:-production}
git fetch -q origin "$branch"
git checkout -q --detach FETCH_HEAD

compose() { docker compose --env-file /etc/trakfin/deploy.env -f deploy/compose.yml "$@"; }
compose up -d --build --wait --wait-timeout 180
docker image prune -f >/dev/null
echo "Running $(git log -1 --format='%h %s')"
