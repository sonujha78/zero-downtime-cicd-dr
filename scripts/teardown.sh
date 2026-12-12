#!/usr/bin/env bash
# Remove this lab and the host changes made by the playbook.
set -u
read -rp "Delete the lab, runner and deploy user? (yes/no) " a
[ "$a" = "yes" ] || exit 0
sudo systemctl disable --now bg-backup.timer bg-restore-drill.timer
sudo rm -f /etc/systemd/system/bg-backup.* /etc/systemd/system/bg-restore-drill.*
sudo systemctl daemon-reload
sudo bash -c 'cd /home/deploy/actions-runner && ./svc.sh stop && ./svc.sh uninstall'
sudo -u deploy bash -c 'cd /srv/bg && docker compose --env-file .env --env-file state/images.env down -v'
sudo rm -rf /srv/bg
docker images --format '{{.Repository}}:{{.Tag}}' | grep -E 'zero-downtime-cicd-dr|demo-app' | xargs -r docker image rm
docker images -q chrislusf/seaweedfs | xargs -r docker image rm
docker image rm amazon/aws-cli postgres:17-alpine nginx:1.28-alpine python:3.13-slim
sudo rm -f /etc/ssh/sshd_config.d/00-hardening.conf /etc/fail2ban/jail.d/sshd.local /usr/local/bin/sops
sudo systemctl restart ssh
sudo systemctl disable --now fail2ban
sudo ufw disable
sudo userdel -r deploy
echo "Done. Now delete the runner on GitHub: Settings > Actions > Runners."
