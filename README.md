# n8n on VPS

Production-ready, self-hosted [n8n](https://n8n.io) on a small VPS: Docker Compose, PostgreSQL, nginx with Let's Encrypt, daily backups with an offsite copy, tested restore and rollback, uptime and disk monitoring, and a monthly maintenance routine.

Built as a complete client project for a fictional small business ([client brief](docs/client-brief.md)): the client owns the server and the domain, their data stays on their server, and there are no per-execution fees.

## Architecture

```
Internet ──► nginx (host, 80/443, TLS via certbot)
                │
                ▼ 127.0.0.1:5678
           n8n container ──► PostgreSQL container (no published port)
                │
   daily backup ▼                      pull over SSH (read-only key)
           ~/backups (7 days) ◄──────────────────── offsite backup server (30 days)

UptimeRobot ──► /healthz/readiness (every 5 min) ──► alert on Down/Up
cron ──► disk-alert.sh (hourly) ──► Telegram when disk ≥ 80%
```

- Firewall (UFW) allows only 22, 80, 443. SSH by key only, root login disabled.
- n8n listens on localhost only, so Docker cannot bypass the firewall.
- Secrets live in `.env` on the server and are never committed.

## What is included

| Area | Result | Docs |
| --- | --- | --- |
| Server | Ubuntu 24.04, non-root user, SSH keys, UFW, Docker | [server-setup.md](docs/server-setup.md) |
| Deployment | n8n + PostgreSQL in Docker Compose, nginx + HTTPS, pinned n8n version | [server-setup.md](docs/server-setup.md), [deploy/](deploy/) |
| Workflows | Lead intake (webhook → Google Sheets → Telegram), daily report, error alerts | [workflows/README.md](workflows/README.md) |
| Backups | Daily DB dump + data volume + config, offsite pull copy, restore tested | [backup-restore.md](docs/backup-restore.md) |
| Updates | Update in a Git branch + PR, rollback tested (about 2 minutes) | [update-procedure.md](docs/update-procedure.md) |
| Monitoring | Uptime check, Telegram alerts for workflow errors and disk usage, log rotation | [maintenance-checklist.md](docs/maintenance-checklist.md) |
| Maintenance | Monthly checklist as a GitHub issue template | [.github/ISSUE_TEMPLATE](.github/ISSUE_TEMPLATE/) |

## Quick start

1. Prepare the server: [server-setup.md, stage 2](docs/server-setup.md).
2. Point a DNS `A` record to the server, copy [`deploy/docker-compose.yml`](deploy/docker-compose.yml) and [`deploy/env.example`](deploy/env.example) to `~/n8n`, create `.env` and start the stack: [server-setup.md, stage 3](docs/server-setup.md).
3. Put [`deploy/nginx/n8n.conf`](deploy/nginx/n8n.conf) in `/etc/nginx/conf.d/` and issue the certificate with certbot.
4. Import the workflows: [workflows/README.md](workflows/README.md).
5. Install the backup script and cron job: [backup-restore.md](docs/backup-restore.md).
6. Set up monitoring and the monthly routine: [maintenance-checklist.md](docs/maintenance-checklist.md).

## Repository layout

```
backup/        backup script
deploy/        docker-compose.yml, env.example, nginx config
docs/          setup, backup/restore, update and maintenance guides, client brief
monitoring/    disk usage alert
workflows/     sanitized n8n workflow exports
```

## Status

Running in production on a VPS since December 2026. Tested: full restore from backup, update with rollback.

## Author

Nazar Zafijovskyi · [LinkedIn](https://www.linkedin.com/in/nazar-zafijovskyi/) · [Upwork](https://www.upwork.com/freelancers/~01594d34246cac0f9b)

Available for self-hosted n8n deployments and maintenance.
