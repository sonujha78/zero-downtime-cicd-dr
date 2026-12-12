#!/usr/bin/env bash
# Shared helpers for deploy.sh and rollback.sh
UPSTREAM=nginx/active/upstream.conf
# shellcheck disable=SC2034
STATE=state/images.env
LOG=deploy.log
DC=(docker compose --env-file .env --env-file "$STATE")

log() { echo "$(date -Is) $*" | tee -a "$LOG"; }

active() { grep -o 'server [a-z]*' "$UPSTREAM" | cut -d' ' -f2; }

probe() {
  docker exec "bg-$1-1" python -c \
    "import urllib.request; urllib.request.urlopen('http://localhost:8000/health', timeout=2)" \
    >/dev/null 2>&1
}

switch_to() {
  echo "upstream app_active { server $1:8000; }" > "$UPSTREAM.tmp"
  mv "$UPSTREAM.tmp" "$UPSTREAM"
  "${DC[@]}" exec -T nginx nginx -t
  "${DC[@]}" exec -T nginx nginx -s reload
  sleep 1
}
