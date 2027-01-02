#!/bin/bash
# Runs on each server every minute. Deploys new commits from the "release" branch.
set -u
cd /opt/cloudlaunch || exit 1

git fetch --quiet origin release || { echo "No release branch yet"; exit 0; }
NEW=$(git rev-parse --short FETCH_HEAD)
LAST=$(cat /var/lib/cloudlaunch.last 2>/dev/null || true)
[ "$NEW" = "$LAST" ] && exit 0

start() {
  docker rm -f web >/dev/null 2>&1
  docker run -d --name web --restart unless-stopped \
    --env-file /etc/cloudlaunch.env \
    -p 80:8000 -e APP_VERSION="$1" -e SERVER_NAME="$(hostname)" "cloudlaunch:$1" >/dev/null
}

healthy() {
  for _ in $(seq 1 10); do
    sleep 2
    curl -fs http://localhost/health >/dev/null && return 0
  done
  return 1
}

OLD=$(docker inspect -f '{{.Config.Image}}' web 2>/dev/null | cut -d: -f2)
git checkout --quiet --force FETCH_HEAD
docker build -q -t "cloudlaunch:$NEW" . || { echo "Build failed for $NEW"; exit 1; }
echo "$NEW" > /var/lib/cloudlaunch.last

if start "$NEW" && healthy; then
  echo "Deployed $NEW"
else
  echo "Health check failed for $NEW"
  if [ -n "$OLD" ]; then
    start "$OLD" && healthy && echo "Rolled back to $OLD"
  fi
  exit 1
fi
