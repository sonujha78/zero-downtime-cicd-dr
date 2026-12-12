# Runbook: pipeline blocked by Trivy

**Symptom:** `build-scan-push` fails at "Scan image, fail on critical issues".

## What already happened
The image was never pushed to GHCR and `cd` skipped the deploy. Production is untouched.

## Fix
1. Open the Trivy table in the job log: package, installed version, fixed version.
2. Upgrade the dependency to the fixed version and push.

## Drill result (2026-12-12)
Added `Django==3.2.0`. Trivy reported critical CVEs (for example CVE-2025-64459,
SQL injection). Push to GHCR and deploy were both skipped. Removing the dependency
restored a green pipeline.
