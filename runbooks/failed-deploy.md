# Runbook: failed deploy

**Symptom:** `deploy.sh` exits with `FAILED health gate`.

## What already happened
Traffic never moved. Users stay on the live color. The script restores the
previous release on the idle color, so rollback stays available.

## Diagnose
1. `docker logs bg-<color>-1` for the color that failed.
2. `tail deploy/deploy.log`

## Fix
Fix the code or config, ship a new image. No user action is needed.
