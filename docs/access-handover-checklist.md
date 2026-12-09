# Access handover checklist

For the administrator, at the end of a project. Goal: every account belongs to the client, the client can recover everything without you, and you keep only the access the maintenance agreement needs.

## 1. Accounts move to the client

| Account | Check | Done |
| --- | --- | --- |
| VPS provider | Registered to the client's email, client pays; you are a team member or have no login at all | [ ] |
| Domain / DNS | Registered to the client; you have no access, or a separate limited user | [ ] |
| n8n | Client has the **owner** account; you have a separate **admin** user (or none) | [ ] |
| Google (Sheets) | The n8n Google credential is connected with the client's account | [ ] |
| Telegram bot | Bot created by the client's account in @BotFather (or transferred with `/transfer`); token in the client's password manager | [ ] |
| UptimeRobot | Client's account; alert contacts are the client's and yours | [ ] |
| Offsite backup storage | Client-owned or covered by the maintenance agreement | [ ] |
| GitHub repository | Transferred to the client, or the client has a copy | [ ] |

## 2. Secrets are in the client's password manager

- [ ] `N8N_ENCRYPTION_KEY` (without it, backups cannot be restored)
- [ ] `POSTGRES_PASSWORD`
- [ ] n8n owner login
- [ ] Webhook secret (`X-Webhook-Secret`) used by the website form
- [ ] Telegram bot token
- [ ] Server root/console access via the VPS provider panel

Secrets are handed over through the password manager's sharing feature, never by email or chat.

## 3. Review who can reach the server

```
# SSH keys allowed for the deploy user: the last field is the key comment
awk '{print $NF}' ~/.ssh/authorized_keys
# users with sudo
getent group sudo
# who logged in recently
last -n 10
```

- [ ] Only expected keys remain: the client's admin key, the maintenance key (if agreed), and the restricted backup key (`homelab-backup-pull` or the client's equivalent).
- [ ] Your personal key is removed if there is no maintenance agreement.
- [ ] No unexpected users with sudo.
- [ ] n8n **Settings → Users**: only expected users.

## 4. Security baseline confirmed

- [ ] `sudo ufw status`: only 22, 80, 443
- [ ] SSH: key only, root login disabled
- [ ] Unattended security updates enabled (see below)
- [ ] Certificate auto-renewal works: `sudo certbot renew --dry-run`

### Unattended security updates

```
sudo apt install -y unattended-upgrades
cat /etc/apt/apt.conf.d/20auto-upgrades
```

Both lines must be `"1"`:

```
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
```

If the file is missing: `sudo dpkg-reconfigure -plow unattended-upgrades` and answer **Yes**.
Check: `sudo unattended-upgrade --dry-run -d 2>&1 | tail -5`.
Security updates install automatically; reboots do not. A pending reboot shows in `/var/run/reboot-required` and is part of the monthly checklist.

## 5. Sign-off

- [ ] Client guide ([client-handover.md](client-handover.md)) filled in and sent
- [ ] Client logged in to n8n and the VPS panel themselves
- [ ] Final test lead from the real website form arrived in the sheet and Telegram
