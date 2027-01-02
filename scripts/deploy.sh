#!/bin/bash
# Runs on each server every minute. A new version is tried on a spare port first.
set -u
cd /opt/cloudlaunch || exit 1

git fetch --quiet origin release || { echo "No release branch yet"; exit 0; }
NEW=$(git rev-parse --short FETCH_HEAD)
LAST=$(cat /var/lib/cloudlaunch.last 2>/dev/null || true)
[ "$NEW" = "$LAST" ] && exit 0

run() { # name, port, version
  docker rm -f "$1" >/dev/null 2>&1
  docker run -d --name "$1" --restart unless-stopped \
    --env-file /etc/cloudlaunch.env \
    -p "$2:8000" -e APP_VERSION="$3" -e SERVER_NAME="$(hostname)" "cloudlaunch:$3" >/dev/null
}

healthy() { # port
  for _ in $(seq 1 10); do
    sleep 2
    curl -fs "http://localhost:$1/health" >/dev/null && return 0
  done
  return 1
}

git checkout --quiet --force FETCH_HEAD
docker build -q -t "cloudlaunch:$NEW" . || { echo "Build failed for $NEW"; exit 1; }
echo "$NEW" > /var/lib/cloudlaunch.last

# Try it privately while the old version keeps serving visitors
if run candidate 127.0.0.1:8001 "$NEW" && healthy 8001; then
  docker rm -f candidate >/dev/null
  run web 80 "$NEW" && healthy 80 && echo "Deployed $NEW"
else
  docker rm -f candidate >/dev/null 2>&1
  echo "Health check failed for $NEW, keeping the old version"
  exit 1
fi
