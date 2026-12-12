#!/usr/bin/env bash
# Usage: rollback.sh   - switch traffic back to the previous color
set -euo pipefail
cd "$(dirname "$0")"
# shellcheck source=lib.sh
source ./lib.sh

cur=$(active)
prev=$(cat state/previous 2>/dev/null || true)
[ -n "$prev" ] || { echo "no previous release recorded"; exit 1; }

if ! probe "$prev"; then
  log "cannot roll back: $prev is not healthy"
  exit 1
fi

switch_to "$prev"
echo "$cur" > state/previous
log "ROLLBACK: $prev is live again (was $cur)"
