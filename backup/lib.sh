#!/usr/bin/env bash
# Shared helpers. Installed in /srv/bg/backup, so ROOT is /srv/bg.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1
set -a
# shellcheck source=/dev/null
. ./.env
set +a
# shellcheck disable=SC2034
BUCKET=backups
# shellcheck disable=SC2034
PG=bg-postgres-1

aws() {
  docker run --rm -i --network bg_bg \
    -e AWS_ACCESS_KEY_ID="$S3_ACCESS_KEY" -e AWS_SECRET_ACCESS_KEY="$S3_SECRET_KEY" \
    -e AWS_DEFAULT_REGION=us-east-1 amazon/aws-cli --endpoint-url http://seaweedfs:8333 "$@"
}

log() { echo "$(date -Is) $*"; }

# Row count of every table in a database, one "table=count" per line.
counts() {
  local q
  q=$(docker exec "$PG" psql -U app -d "$1" -At -c "SELECT string_agg(format('SELECT %L||''=''||count(*) FROM %I', tablename, tablename), ' UNION ALL ' ORDER BY tablename) FROM pg_tables WHERE schemaname='public'")
  [ -n "$q" ] || return 0
  docker exec "$PG" psql -U app -d "$1" -At -c "$q"
}
