#!/usr/bin/env bash
# Dump the app database to S3 storage and keep only the newest backups.
set -euo pipefail
# shellcheck source=lib.sh
source "$(dirname "$0")/lib.sh"

RETENTION=${RETENTION:-7}
ts=$(date -u +%Y%m%dT%H%M%SZ)
key="pg/app-$ts.dump"

log "backup start: $key"
docker exec "$PG" pg_dump -U app -Fc app | aws s3 cp - "s3://$BUCKET/$key"
counts app | aws s3 cp - "s3://$BUCKET/$key.counts"

size=$(aws s3 ls "s3://$BUCKET/$key" </dev/null | awk -v k="${key##*/}" '$4==k {print $3}')
if [ "${size:-0}" -le 0 ]; then
  log "FAIL: uploaded backup is empty"
  exit 1
fi
log "backup OK: $key ($size bytes)"

old=$(aws s3 ls "s3://$BUCKET/pg/" </dev/null | awk '{print $4}' | grep '\.dump$' | sort | head -n -"$RETENTION" || true)
for k in $old; do
  aws s3 rm "s3://$BUCKET/pg/$k" </dev/null >/dev/null
  aws s3 rm "s3://$BUCKET/pg/$k.counts" </dev/null >/dev/null
  log "retention: deleted $k"
done
