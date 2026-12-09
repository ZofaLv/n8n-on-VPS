# Your n8n server: client guide

*For: Pixel & Pine Studio. Handover date: <HANDOVER_DATE>.*

This page is for you, the studio owner. It explains what you received and what to do if something looks wrong. No technical knowledge is needed.

## What you have

- **Your own automation server** at `https://<N8N_HOST>`. It runs n8n, a tool that connects your website, Google Sheets and Telegram.
- **Three automations** that run on their own:

| Automation | What it does | When |
| --- | --- | --- |
| Lead intake | A request from the website form is added to the "Leads" sheet and posted to the team's Telegram | Within a minute of the request |
| Daily report | A summary of yesterday's requests is posted to Telegram | Every morning at 09:00 (Kyiv) |
| Error alert | If an automation fails, a warning is posted to Telegram | Immediately |

- **Safety net:** a backup every night, a copy kept off the server for 30 days, and outside monitoring that checks the server every 5 minutes.

## What you own

Everything is registered to the studio. Keep these logins in the studio's password manager.

| Account | Used for | Owner |
| --- | --- | --- |
| VPS provider (<VPS_PROVIDER>) | The server itself, monthly payment | Studio |
| Domain registrar / DNS (<DNS_PROVIDER>) | The address `<N8N_HOST>` | Studio |
| n8n owner account | Logging in to `https://<N8N_HOST>` | Studio |
| Google account | The "Leads" spreadsheet | Studio |
| Telegram bot (via @BotFather) | Notifications to the team group | Studio |
| UptimeRobot | Down / Up alerts | Studio |
| Backup storage | Offsite copy of the backups | <BACKUP_OWNER> |

**The encryption key** (`N8N_ENCRYPTION_KEY`) is stored in your password manager under "n8n encryption key". Without it, a backup cannot be restored. Never share it in chat or email.

## Monthly costs

| Item | Cost |
| --- | --- |
| Server | <VPS_PRICE> per month |
| Domain | <DOMAIN_PRICE> per year |
| n8n, Google Sheets, Telegram, UptimeRobot | Free plans |
| Maintenance (optional) | <MAINTENANCE_PRICE> per month, see below |

## Everyday use

- New requests appear in the "Leads" sheet. Use the **status** column to track them (for example: new, contacted, won, lost). The automations do not change this column.
- You can log in to n8n to look around. Please do not delete or switch off the three automations. If you want a change, ask your administrator.

## If something looks wrong

| You notice | What it means | What to do |
| --- | --- | --- |
| Telegram: **"Monitor is DOWN"** | The server or n8n is not responding | Usually it recovers by itself within minutes ("Monitor is UP"). If not within 30 minutes, contact your administrator |
| Telegram: **error alert** from an automation | One request was not processed | Forward the message to your administrator. Check the website form email in the meantime |
| Telegram: **disk alert** | The server is running out of space | Forward to your administrator, not urgent the same day |
| No morning report | The report did not run | Contact your administrator |
| Website form requests are missing in the sheet | The lead automation may be off | Contact your administrator and check the website form email |

Your requests are never lost on the website side: the form still emails them as before, so nothing is missed while a problem is fixed.

## Maintenance

With the optional maintenance plan, your administrator once a month: checks the server, backups and disk, installs updates for n8n and the system, tests a restore every quarter, and sends you a short report. Details: [maintenance-checklist.md](maintenance-checklist.md).

Without it, the server keeps running and backing up on its own, but updates and checks are your responsibility.

## Contact

Administrator: <ADMIN_NAME>, <ADMIN_CONTACT>. Response time: <RESPONSE_TIME>.
