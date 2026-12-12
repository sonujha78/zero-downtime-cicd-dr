# Runbook: restore from backup

**Backups:** daily 02:00 to `s3://backups/pg/`, last 7 kept.
**Proof:** a weekly restore drill restores the newest backup into a temporary
database and compares row counts. A backup that was never restored is not a backup.

## Check the schedule
`systemctl list-timers 'bg-*'` and `journalctl -u bg-backup.service -n 20`

## Run a drill now
`sudo -u deploy /srv/bg/backup/restore-drill.sh`

## Real recovery (live database is damaged)
1. Stop writes: `docker stop bg-blue-1 bg-green-1`
2. Pick a dump: `aws s3 ls s3://backups/pg/`
3. Restore into a new database first, verify row counts, then switch the app to it.
4. Start the app again with `./deploy/rollback.sh` or a fresh deploy.

## Drill results (2026-12-12)
- Normal backup restored, row counts matched (51 rows).
- Corrupted dump: drill failed with exit code 1 and a clear message.
- Retention keeps only the newest N backups.
- Bug found by the drills: the size check matched two files (`.dump` and
  `.dump.counts`), so the empty-backup guard was silently skipped. Fixed with an exact name match.
