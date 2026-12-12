#!/usr/bin/env bash
# Restore the latest backup into a temporary database and verify the row counts.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"

latest=$(aws s3 ls "s3://$BUCKET/pg/" </dev/null | awk '{print $4}' | grep '\.dump$' | sort | tail -n 1 || true)
if [ -z "$latest" ]; then
  log "FAIL: no backup found"
  exit 1
fi

tmp="drill_$(date -u +%H%M%S)"
trap 'docker exec "$PG" psql -U app -d postgres -qc "DROP DATABASE IF EXISTS $tmp" >/dev/null' EXIT

log "restoring $latest into temporary database $tmp"
docker exec "$PG" psql -U app -d postgres -qc "CREATE DATABASE $tmp"
if ! aws s3 cp "s3://$BUCKET/pg/$latest" - </dev/null | docker exec -i "$PG" pg_restore -U app -d "$tmp" --no-owner --exit-on-error; then
  log "FAIL: could not restore $latest (corrupt or unreadable backup)"
  exit 1
fi

expected=$(aws s3 cp "s3://$BUCKET/pg/$latest.counts" - </dev/null)
actual=$(counts "$tmp")

if [ -n "$expected" ] && [ "$expected" = "$actual" ]; then
  log "PASS: restored data matches the backup ($(echo "$actual" | tr '\n' ' '))"
else
  log "FAIL: expected [$expected] but restored [$actual]"
  exit 1
fi
