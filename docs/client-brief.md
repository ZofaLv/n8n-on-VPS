# Client Brief: Self-Hosted n8n for a Small Design Studio

*Fictional client for a learning/portfolio project. Version 2, 2026-12-04.*

## 0. Client profile

- **Name:** Pixel & Pine Studio (fictional)
- **Location:** Lviv, Ukraine; clients in EU
- **Contact:** studio owner, non-technical, wants "set up once and forget"
- **Volume:** ~40-60 form requests per month
- **Tools today:** website (Tilda), Google Workspace, Telegram group for the team

## 1. Client

- **Business:** small design studio, 6 people.
- **Channel:** project requests arrive through a contact form on the studio website.
- **Current pain:** requests are copied by hand into a spreadsheet; the team often notices new leads late; nobody is alerted when something breaks.

## 2. Goal

Run the studio's own n8n instance on a server the client owns, so lead handling is automated, data stays under the client's control, and there is no per-execution fee.

## 3. Scope

### In scope
1. Provision and secure a VPS (client-owned account, client-owned domain).
2. Deploy n8n with Docker Compose, PostgreSQL and a reverse proxy with automatic HTTPS.
3. Three workflows:
   - **Lead intake:** website form webhook -> new row in Google Sheets -> Telegram notification to the team.
   - **Daily report:** every morning, a summary of yesterday's leads sent to Telegram.
   - **Error alert:** any failed workflow sends a Telegram alert.
4. Automated backups (database + n8n encryption key handling) with a tested restore.
5. Update and monitoring procedure.
6. Handover documentation for the client.

### Out of scope
- Letting the client's team build or edit workflows is allowed for their own instance, but training on workflow design is a separate service.
- Website changes beyond pointing the form to the webhook URL.
- Hosting n8n for other companies.

## 4. Requirements

| Area | Requirement |
|---|---|
| Ownership | Server, domain and all accounts belong to the client |
| Data | Stays on the client's server; credentials are never stored in the repository |
| Availability | Monitored; alert if the instance is down |
| Backups | Daily, kept off the server, restore tested |
| Security | SSH keys only, firewall (22/80/443), HTTPS, unattended security updates |
| Cost | Server + domain target about $20 in total for the first month |
| Documentation | English README and a one-page client guide |

## 5. Technical Plan (summary)

- Ubuntu 24.04 LTS, 2 vCPU / 4 GB RAM (upgrade to 8 GB if needed), EU region.
- Docker Compose: n8n + PostgreSQL + Caddy (or Traefik).
- `N8N_ENCRYPTION_KEY` generated once and stored separately from the server.
- Execution data pruning enabled to protect disk space.
- n8n stays on the Community Edition; no enterprise-licensed features are used.

## 6. Deliverables

- [ ] Running n8n at `https://n8n.<client-domain>`
- [ ] Git repository with `docker-compose.yml`, `.env.example`, README, scripts
- [ ] Three exported workflows (`workflows/*.json`)
- [ ] Backup script and a recorded restore test
- [ ] Update procedure and monthly maintenance checklist
- [ ] Client handover guide

## 7. Success Criteria

1. A form submission appears in Google Sheets and Telegram within one minute.
2. The instance survives a server reboot without manual steps.
3. n8n is fully restored from a backup onto a clean server.
4. A second deployment from the README works from scratch.

## 8. Timeline

About 4-5 weeks at 5-6 hours per week (7 stages).
