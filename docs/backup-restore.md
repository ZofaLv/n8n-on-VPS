# Backup and restore

How the n8n stack (n8n + PostgreSQL in Docker Compose, behind host nginx) is backed up, copied offsite, and restored. The restore procedure below was tested end to end on 2026-12-07.

## What is backed up

| File | Contents | Why it matters |
| --- | --- | --- |
| `n8n-db-<TS>.sql.gz` | `pg_dump` of the n8n database (workflows, credentials, executions, users) | Credentials inside are encrypted with `N8N_ENCRYPTION_KEY` |
| `n8n-data-<TS>.tar.gz` | The `n8n_data` volume (`/home/node/.n8n`) | Instance settings, binary data |
| `n8n-config-<TS>.tar.gz` | `.env`, `docker-compose.yml`, nginx site config | **`.env` holds `N8N_ENCRYPTION_KEY`.** Without it the restored credentials cannot be decrypted |

All files are created with mode `600`. Treat them as secrets.

## Schedule and retention

| Where | What | When | Kept |
| --- | --- | --- | --- |
| VPS | `backup/backup.sh` via cron of the `deploy` user | daily, 04:30 Kyiv time | 7 days |
| Offsite (home server) | pulls `~/backups` from the VPS with rsync over SSH | daily, 05:00 Kyiv time | 30 days |

VPS crontab (server clock may differ from your local time zone, check with `date`):

```
30 3 * * * $HOME/n8n/backup/backup.sh >> $HOME/backups/backup.log 2>&1
```

## Offsite copy (pull model)

The backup server connects to the VPS and pulls the files. Nothing on the home network is exposed, and the VPS holds no credentials for the backup server.

1. On the backup server, create a dedicated key without a passphrase:
   ```
   ssh-keygen -t ed25519 -f ~/.ssh/n8n_vps_backup -N "" -C "homelab-backup-pull"
   ```
2. On the VPS, add the public key to `~/.ssh/authorized_keys` with restrictions, so it can only **read** the backup folder (no shell, no forwarding):
   ```
   restrict,command="/usr/bin/rrsync -ro /home/deploy/backups" ssh-ed25519 AAAA... homelab-backup-pull
   ```
3. On the backup server, create the target folder and test the pull:
   ```
   mkdir -p <BACKUP_TARGET> && chmod 700 <BACKUP_TARGET>
   rsync -av -e "ssh -i ~/.ssh/n8n_vps_backup" deploy@<SERVER_IP>: <BACKUP_TARGET>/
   ```
4. Check that the key is restricted. This must **fail** with `rrsync error: Not invoked via sshd`:
   ```
   ssh -i ~/.ssh/n8n_vps_backup deploy@<SERVER_IP>
   ```
5. Schedule it (crontab on the backup server):
   ```
   0 5 * * * rsync -a -e "ssh -i $HOME/.ssh/n8n_vps_backup" deploy@<SERVER_IP>: <BACKUP_TARGET>/ >> /var/log/n8n-vps-pull.log 2>&1
   30 5 * * * find <BACKUP_TARGET> -name 'n8n-*' -mtime +30 -delete
   ```

`--delete` is intentionally **not** used: if the VPS is compromised and its backups are wiped, the offsite copies survive.

In the reference setup `<BACKUP_TARGET>` is a folder on a ZFS mirror (with automatic snapshots) on a Proxmox host.

## Restore

**On a new server, first copy the backup files to `~/backups`.** The offsite key is read-only, so upload from a computer that has a copy (or first download one from the backup server):

```
# from your computer (PowerShell), whole folder
scp -r -i <YOUR_KEY> <LOCAL_COPY>\backups deploy@<SERVER_IP>:~/
# on the server
chmod 700 ~/backups && chmod 600 ~/backups/*
```

For a real recovery use the folder `~/n8n` (volume `n8n_n8n_data`) and skip everything marked *test only*.

The same steps work for a real recovery on a new server and for a test next to the running instance. For a test, use a different folder (the folder name becomes the Compose project name, so volumes do not clash) and a different local port.

```
mkdir -p ~/restore-test && cd ~/restore-test
TS=<timestamp, e.g. 20261207-223001>

# 1. Config (.env, compose file, nginx config)
tar xzf ~/backups/n8n-config-$TS.tar.gz
# test only: use another port
sed -i 's/127.0.0.1:5678:5678/127.0.0.1:5679:5678/' docker-compose.yml

# 2. Create containers and volumes without starting n8n
docker compose create

# 3. n8n data volume (<project>_n8n_data)
docker run --rm -v restore-test_n8n_data:/data -v ~/backups:/backup:ro alpine \
  sh -c "tar xzf /backup/n8n-data-$TS.tar.gz -C /data && chown -R 1000:1000 /data"

# 4. Database
docker compose up -d postgres        # wait until healthy: docker compose ps
gunzip -c ~/backups/n8n-db-$TS.sql.gz | \
  docker compose exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -q -v ON_ERROR_STOP=1' > /dev/null && echo DB OK
```

**Test only:** deactivate all workflows before starting n8n, otherwise the copy runs schedules and sends real messages with the real credentials:

```
docker compose exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "UPDATE workflow_entity SET active = false"'
# n8n 2.x also tracks the active version:
docker compose exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -c "UPDATE workflow_entity SET \"activeVersionId\" = NULL"'
```

*Test only:* to open a test copy over `http://localhost` (no TLS), add `N8N_SECURE_COOKIE: "false"` to the n8n `environment` block. Do not use this in production.

```
# 5. Start n8n
docker compose up -d
docker compose logs n8n --tail 20    # wait for "Editor is now accessible via"
```

For a test copy, open it through an SSH tunnel from your computer:

```
ssh -i <YOUR_KEY> -L 5679:127.0.0.1:5679 deploy@<SERVER_IP>
# then browse to http://localhost:5679
```

For a real recovery on a new server, continue with [Recovery on a new server](#recovery-on-a-new-server).

### Recovery on a new server

Tested on 2026-12-09: OS reinstalled, server rebuilt from this repository and restored from the backup in **1 h 10 min** (n8n downtime 51 min by the uptime monitor).

After stage 2 of [server-setup.md](server-setup.md) and the restore steps above (in `~/n8n`, workflows stay active):

1. **nginx and HTTPS.** Use the template from the repository, **not** `n8n.conf` from the config archive: certbot changed that copy and it points to certificates that do not exist on the new server, so `nginx -t` fails.
   ```
   sudo apt install -y nginx certbot python3-certbot-nginx
   sed 's/workflows.example.com/<N8N_HOST>/g' n8n.conf | sudo tee /etc/nginx/conf.d/n8n.conf > /dev/null   # deploy/nginx/n8n.conf copied to the server
   sudo nginx -t && sudo systemctl reload nginx
   sudo certbot --nginx -d <N8N_HOST>
   sudo certbot renew --dry-run
   ```
   If the IP changed, update the DNS `A` record first.
2. **Scripts and cron.** Copy `backup/` and `monitoring/` from the repository to `~/n8n/`, then:
   ```
   chmod 700 ~/n8n/backup/backup.sh ~/n8n/monitoring/disk-alert.sh
   crontab ~/backups/crontab.txt      # saved before the rebuild with: crontab -l > ~/backups/crontab.txt
   ```
3. **Docker log rotation** and **disk alert**: see [maintenance-checklist.md](maintenance-checklist.md) (`~/.config` does not exist on a new server: `mkdir -p ~/.config`).
4. **Offsite key.** Add the restricted `homelab-backup-pull` line to `~/.ssh/authorized_keys` again. On the backup server run `ssh-keygen -R <SERVER_IP>` and one manual pull.
5. **Backup.** Run `~/n8n/backup/backup.sh` once by hand.

### Verify

- [ ] All workflows are present.
- [ ] Credentials (e.g. Google Sheets, Telegram) open without `Credentials could not be decrypted`. This proves the encryption key in the backup matches the database.
- [ ] Execution history is present up to the backup time.
- [ ] (Real recovery) Re-activate workflows and send a test request to the webhook.

### Known messages

- `Last session crashed` on first start after a restore. Harmless: the data volume was archived while n8n was running, so it contains n8n's crash journal. It appears once.

### Clean up a test restore

The test folder contains `.env` with the encryption key, so remove it completely:

```
cd ~/restore-test && docker compose down -v
cd ~ && rm -rf ~/restore-test
docker volume ls | grep restore-test   # should print nothing
```

## Test log

| Date | Backup used | Result |
| --- | --- | --- |
| 2026-12-09 | `20261209-230405` | Full rebuild of the production server after OS reinstall: 1 h 10 min, downtime 51 min. Lead webhook test passed. |
| 2026-12-07 | `20261207-223001` | Full restore next to production. Workflows, credentials and executions intact. Offsite copy checksums (sha256) matched the VPS originals. |
