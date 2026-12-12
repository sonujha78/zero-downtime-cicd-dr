# Runbook: rollback

**When:** a release passed the health gate but is wrong in production.

1. `./deploy/rollback.sh` switches Nginx to the previous color (seconds, no downtime).
2. `curl localhost:8080/version` to confirm.
3. `tail deploy/deploy.log` to see the history.

If it refuses, the previous color is unhealthy: check `docker logs bg-<color>-1`.
