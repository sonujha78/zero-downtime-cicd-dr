#!/usr/bin/env bash
# Usage: deploy.sh <image> <version>
# Starts the release on the idle color, switches traffic only if it is healthy.
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=lib.sh
source ./lib.sh

IMAGE=${1:?usage: deploy.sh <image> <version>}
VERSION=${2:?usage: deploy.sh <image> <version>}

old=$(active)
if [ "$old" = blue ]; then new=green; else new=blue; fi
NEW_UP=${new^^}
log "deploy start: $IMAGE ($VERSION) to $new, live is $old"

cp "$STATE" "$STATE.bak"
sed -i "/^${NEW_UP}_/d" "$STATE"
printf '%s_IMAGE=%s\n%s_VERSION=%s\n' "$NEW_UP" "$IMAGE" "$NEW_UP" "$VERSION" >> "$STATE"
"${DC[@]}" up -d --no-deps --force-recreate "$new"

passes=0
for _ in $(seq 1 15); do
  if probe "$new"; then passes=$((passes + 1)); else passes=0; fi
  [ "$passes" -ge 3 ] && break
  sleep 2
done

if [ "$passes" -lt 3 ]; then
  log "FAILED health gate for $new. Traffic stays on $old"
  mv "$STATE.bak" "$STATE"
  "${DC[@]}" up -d --no-deps --force-recreate "$new"
  for _ in $(seq 1 20); do probe "$new" && break; sleep 2; done
  log "restored previous release on $new, rollback stays available"
  exit 1
fi

switch_to "$new"
sleep 2
if ! curl -fsS localhost:8080/health >/dev/null; then
  log "post-switch check failed. Rolling back to $old"
  switch_to "$old"
  exit 1
fi

rm -f "$STATE.bak"
echo "$old" > state/previous
log "SUCCESS: $new is live, version $VERSION, previous=$old"
