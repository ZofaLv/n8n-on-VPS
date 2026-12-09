# Maintenance

What keeps this n8n server healthy, what is automated, and the monthly checklist. About 30–45 minutes a month.

## What runs automatically

| What | How | Schedule | Alert |
| --- | --- | --- | --- |
| Uptime check | UptimeRobot, HTTP(s) monitor on `https://<N8N_HOST>/healthz/readiness` (checks n8n and the database) | every 5 min | email / Telegram on Down and Up |
| Workflow errors | `Error alert` workflow, set as the error workflow of the other workflows | on failure | Telegram |
| Backup | `backup/backup.sh` via cron (see [backup-restore.md](backup-restore.md)) | daily | check `~/backups/backup.log` |
| Offsite copy | backup server pulls `~/backups` over SSH | daily | check the pull log on the backup server |
| Disk usage | `monitoring/disk-alert.sh` via cron | hourly | Telegram when `/` is 80% full or more |
| Execution pruning | n8n `EXECUTIONS_DATA_PRUNE=true`, `EXECUTIONS_DATA_MAX_AGE=168` | continuous | — |
| Docker log rotation | `/etc/docker/daemon.json`: `json-file`, `max-size 10m`, `max-file 3` | continuous | — |
| TLS certificate | certbot timer | twice a day | certbot emails before expiry |

## Setup notes

**Docker log rotation** (applies to containers created after the change):

```
echo '{"log-driver":"json-file","log-opts":{"max-size":"10m","max-file":"3"}}' | sudo tee /etc/docker/daemon.json
sudo systemctl restart docker
cd ~/n8n && docker compose up -d --force-recreate
docker inspect n8n-n8n-1 --format '{{.HostConfig.LogConfig}}'   # max-file:3 max-size:10m
```

**Disk alert.** Telegram credentials live outside the repository in `~/.config/n8n-alert.env` (mode `600`). Create it with `mkdir -p ~/.config && nano ~/.config/n8n-alert.env`; use `NAME=value` with no spaces around `=`:

```
TG_TOKEN=<BOT_TOKEN>
TG_CHAT_ID=<TELEGRAM_CHAT_ID>
```

```
chmod 700 ~/n8n/monitoring/disk-alert.sh
THRESHOLD=1 ~/n8n/monitoring/disk-alert.sh     # test: must send a message
# crontab:
0 * * * * $HOME/n8n/monitoring/disk-alert.sh
```

## Monthly checklist

Open a GitHub issue from the **Monthly maintenance** template and tick the items.

**Health**
- [ ] UptimeRobot: uptime for the month, any incidents explained
- [ ] `docker compose ps`: both containers `Up`, Postgres `healthy`
- [ ] `docker compose logs n8n --since 720h | grep -i -E "error|deprecat" | tail -20`: new warnings added to the backlog in [update-procedure.md](update-procedure.md)
- [ ] n8n Executions: failed executions reviewed

**Backups**
- [ ] `tail ~/backups/backup.log`: a backup every day
- [ ] Offsite copy has today's files
- [ ] Restore test (quarterly, see [backup-restore.md](backup-restore.md)), add a line to its test log

**Disk and cleanup**
- [ ] `df -h /` below 70%
- [ ] `docker system df`; remove images older than the previous version (`docker image ls`, `docker rmi <image>`)
- [ ] Oldest execution is not older than 7 days:
  `docker compose exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "SELECT count(*), min(\"startedAt\") FROM execution_entity"'`

**Updates and security**
- [ ] Version behind the `stable` tag checked; update if newer (see [update-procedure.md](update-procedure.md))
- [ ] `sudo apt update && sudo apt list --upgradable`; apply security updates, reboot if required, check n8n after reboot
- [ ] `sudo certbot certificates`: certificate valid for more than 30 days
- [ ] `sudo ufw status`: only 22, 80, 443
- [ ] Users and credentials in n8n: nobody unexpected, unused credentials removed

**Report**
- [ ] Short summary for the client: uptime, incidents, updates applied, next steps
