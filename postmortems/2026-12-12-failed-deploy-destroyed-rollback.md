# Postmortem: a failed deploy removed the rollback target (found in drills)

**Date:** 2026-12-12 | **Type:** bug found while drilling

## Impact
None in production. Found before the pipeline went live.

## What happened
After a deliberately broken release, `rollback.sh` answered "green is not healthy". The failed deploy had stopped the idle color, and that color held the previous good release.

## Root cause
`deploy.sh` stopped the idle color on failure instead of putting the previous release back.

## Fix
- Save the state file before deploying and restore it on failure.
- Recreate the previous release and wait until it is healthy before exiting.
- Pause briefly after `nginx -s reload` and verify the live version.

## Result
Rerun drills: failed deploy, rollback, good deploy. Every request returned 200.

## Lesson
Test the failure path as carefully as the success path.
