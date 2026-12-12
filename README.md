# Zero-Downtime CI/CD with Rollback, Backup and Disaster Recovery

![ci](https://github.com/sonujha78/zero-downtime-cicd-dr/actions/workflows/ci.yml/badge.svg)

A delivery pipeline that builds, scans and deploys an app with blue-green switching, refuses bad releases, and proves its database backups by restoring them. Everything runs on one laptop. No Kubernetes.

![Overview](docs/overview.png)

## Why I built it
Deployments are a common cause of incidents, and a backup that was never restored is only a hope. This project ships often without downtime, rolls back in seconds, and restores backups on a schedule to check they work.

## How a release travels
```mermaid
flowchart LR
  P["Push to main"] --> CI["ci: lint, test, build"]
  CI --> T{"Trivy: critical CVE?"}
  T -- yes --> B["Blocked, nothing pushed"]
  T -- no --> G[("GHCR image")]
  G --> CD["cd on self-hosted runner"]
  CD --> I["Start idle color"]
  I --> H{"Health gate"}
  H -- fail --> K["Traffic stays, previous release restored"]
  H -- pass --> S["Nginx reload to new color"]
  S --> L["Live"]
```

## Runtime and backups
```mermaid
flowchart LR
  U["User"] --> N["Nginx"]
  N --> BL["blue"]
  N --> GR["green"]
  BL --> PG[("PostgreSQL")]
  GR --> PG
  TM["systemd timers"] --> BK["backup.sh"]
  BK --> SW[("SeaweedFS S3")]
  TM --> RD["restore-drill.sh"]
  SW --> RD
  RD --> TMP[("temporary database")]
```
Nginx reads the active color from one small upstream file. Switching means rewriting that file and running `nginx -s reload`, which keeps existing connections alive.

## Failures I injected
| Failure | What stopped it | Result |
|---|---|---|
| Dependency with a critical CVE (Django 3.2.0) | Trivy in `ci` | Image never pushed, `cd` skipped the deploy |
| Release that passes tests but breaks at runtime | Health gate in `deploy.sh` | `cd` failed, traffic stayed on the live color (about 40 s to detect) |
| Bad release already live | `rollback.sh` | Previous color live again in seconds |
| Corrupted backup file | `restore-drill.sh` | Exit code 1 and a clear message |
| Backups piling up | Retention in `backup.sh` | Only the newest N are kept |

Request loops ran during four deploy and rollback drills (300, 670, 540 and 752 requests). Every request returned 200.

![Trivy](docs/trivy-blocked.png)
![Health gate](docs/cd-health-gate-failed.png)
![Runs](docs/actions-runs-2.png)

Runbooks: [failed deploy](runbooks/failed-deploy.md), [rollback](runbooks/rollback.md), [vulnerable image](runbooks/vulnerable-image.md), [restore from backup](runbooks/restore-from-backup.md), [drill log](runbooks/drill-log.md).
Postmortems: [bad release blocked](postmortems/2026-12-12-bad-release-blocked.md), [failed deploy destroyed the rollback](postmortems/2026-12-12-failed-deploy-destroyed-rollback.md).

## Implementation steps
1. Repository skeleton, `.gitignore`, MIT license.
2. Ansible: UFW, SSH hardening, fail2ban, non-root `deploy` user, `age` and a checksum-verified `sops`.
3. FastAPI app with `/health`, multi-stage Dockerfile, non-root user, tests run inside the build.
4. CI: hadolint, yamllint, shellcheck, tests, Trivy (pinned by commit SHA), push to GHCR.
5. Blue-green stack: two app colors, PostgreSQL and Nginx with a switchable upstream.
6. `deploy.sh`: start the idle color, pass a health gate, switch, re-check, record the version.
7. `rollback.sh`: one command back to the previous color.
8. CD: a self-hosted runner deploys after `ci` succeeds.
9. Secrets: encrypted with SOPS and age, decrypted only during deploy, plaintext blocked in CI.
10. Backups: `pg_dump` to SeaweedFS (S3 API), retention, daily systemd timer.
11. Restore drill into a temporary database with row-count verification, weekly timer.
12. Failure drills, runbooks, postmortems.

## Challenges and fixes
| Problem | Cause | Fix |
|---|---|---|
| A failed deploy left no rollback | The script stopped the idle color, which held the previous release | Restore the previous release and wait for it to be healthy |
| Rollback refused right after a failed deploy | It ran before the restored container was ready | Deploy waits for health before exiting |
| Switch not visible instantly | `nginx -s reload` only signals the workers | Short pause after reload, then verify |
| The "empty backup" guard never ran | `aws s3 ls` matched `.dump` and `.dump.counts`, so the size was two numbers | Match the exact file name |
| SeaweedFS crash loop | The container user could not read a `600` config file | `644` file inside a `700` directory |
| shellcheck failed in CI | It does not follow `source` by default | `shellcheck -x -P SCRIPTDIR` |
| Ansible timed out asking for sudo | Ubuntu 26.04 uses sudo-rs | `ansible_become_exe=/usr/bin/sudo.ws` |
| MinIO in the original plan | Community repository archived | SeaweedFS |

## Run it
Tested on Ubuntu 26.04 with Docker 29 and Ansible core 2.20. The playbook changes your host (firewall, SSH), so read it first.

```bash
(cd ansible && ansible-playbook playbook.yml -K)
```
Then create a key (`age-keygen`), set its public key in `.sops.yaml`, encrypt your own `secrets/prod.enc.env`, register a self-hosted runner labelled `bg-deploy` as the `deploy` user, and push to `main`. Use a private repository for a self-hosted runner.

Clean up with `./scripts/teardown.sh`.

## Limitations
- One machine: a host failure takes everything down.
- Backups sit on the same host. Real disaster recovery needs an off-site copy.
- Blue and green share one database, so schema changes must work with both versions. There is no migration tooling.
- Unit tests do not use a database, which is why a release with a broken database query passed CI. See the postmortem.
- Failure alerts are GitHub's workflow emails only. Slack or email webhooks are not built.
- Terraform from the original plan is not used. Compose creates the network and volumes.
- One age key, no rotation. Trivy ignores vulnerabilities with no fix yet.
- The self-hosted runner can run Docker, which is close to root on the host.

## Lessons learned
- Drills found real bugs in my own scripts. Run the failure path, not just the happy path.
- A backup is proven only after a restore.
- Tests that skip the database cannot catch a database problem. The health gate caught it.
- Keep the previous release running until the new one has proved itself.
- Pin tools by commit or digest, including the scanner.

## License
MIT
