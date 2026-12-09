---
name: Monthly maintenance
about: Monthly health, backup, update and security check of the n8n server
title: "Maintenance YYYY-MM"
labels: maintenance
---

See [docs/maintenance-checklist.md](../../docs/maintenance-checklist.md) for the commands.

**Health**
- [ ] UptimeRobot uptime for the month: ___ %, incidents explained
- [ ] Containers `Up`, Postgres `healthy`
- [ ] New log warnings added to the backlog
- [ ] Failed executions reviewed

**Backups**
- [ ] Daily backups present in `backup.log`
- [ ] Offsite copy has today's files
- [ ] Restore test (quarterly)

**Disk and cleanup**
- [ ] Disk usage: ___ % (below 70%)
- [ ] Old Docker images removed
- [ ] Oldest execution not older than 7 days

**Updates and security**
- [ ] n8n: current ___ , stable ___ , updated: yes / no
- [ ] OS security updates applied
- [ ] TLS certificate valid > 30 days
- [ ] Firewall: only 22, 80, 443
- [ ] n8n users and credentials reviewed

**Report**
- [ ] Summary sent to the client

**Notes**

