# Postmortem: release with a broken health check (drill)

**Date:** 2026-12-12 | **Type:** planned drill

## Impact
None for users. Traffic stayed on the live color.

## Timeline (IST)
- Pushed a commit whose `/health` queried a table that does not exist.
- `ci` passed: tests do not use a database, and the image had no critical CVE.
- 16:17:58 `cd` started the new release on the idle color.
- 16:18:37 health gate failed after about 40 s. Traffic stayed on the live color.
- 16:18:41 the previous release was restored on the idle color, so rollback stayed available.
- The workflow turned red and the version check was skipped.

## Root cause
The release depended on a database change that was never applied. Unit tests ran without a database, so CI could not see it.

## What went well
The health gate stopped the release before any user saw it.

## Action items
- Add an integration test against a real PostgreSQL in CI.
- Add migrations and apply them before the health gate.
