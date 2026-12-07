# Updating n8n

How to update the n8n version on the server, verify it, and roll back. The procedure was tested on 2026-12-08 (3.4.4 → 3.4.5, rollback and update again). The rollback took about 2 minutes.

## Rules

- Pin an exact version in `.env` (`N8N_VERSION=3.4.5`). Never run `latest`, `next` or `beta` in production.
- Target the version behind the `stable` tag. Check it with:
  ```
  docker pull docker.n8n.io/n8nio/n8n:stable
  docker run --rm --entrypoint n8n docker.n8n.io/n8nio/n8n:stable --version
  ```
- Read the release notes before a **minor or major** update (`3.4 → 3.5`, `3.x → 4.0`): https://docs.n8n.io/changelog/release-notes and the n8n GitHub releases. Patch updates (`3.4.4 → 3.4.5`) contain fixes only.
- Make the change in a Git branch (`update-n8n-YYYY-MM`) and merge it with a pull request after the server is verified.
- Never skip the backup in step 1: a newer n8n migrates the database, and an older version cannot run on the migrated database.

## 1. Rollback point

```
cd ~/n8n
~/n8n/backup/backup.sh
ls -t ~/backups | head -3          # note the timestamp, e.g. 20261208-000919
cp .env .env.bak-<OLD_VERSION>
```

## 2. Update

```
sed -i 's/^N8N_VERSION=.*/N8N_VERSION=<NEW_VERSION>/' .env
grep N8N_VERSION .env
docker compose pull n8n
docker compose up -d
```

## 3. Verify

```
docker compose ps                         # n8n Up
docker compose exec n8n n8n --version     # <NEW_VERSION>
docker compose logs n8n --tail 30         # "Recorded version change", "Editor is now accessible via", no migration errors
```

- [ ] Editor opens at `https://<N8N_HOST>` and all workflows are active.
- [ ] Production test of the lead webhook (see [workflows/README.md](../workflows/README.md)) returns `status: ok`, adds a sheet row and sends a Telegram message.
- [ ] Read the deprecation warnings in the log and add them to the backlog below.

When everything works, delete the `.env` copy (it contains secrets): `rm .env.bak-<OLD_VERSION>`.

## 4. Rollback

Restore the old version **together with** the database from step 1:

```
cd ~/n8n
docker compose stop n8n
cp .env.bak-<OLD_VERSION> .env
gunzip -c ~/backups/n8n-db-<TS>.sql.gz | \
  docker compose exec -T postgres sh -c 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -q -v ON_ERROR_STOP=1' > /dev/null && echo DB OK
docker compose up -d
docker compose exec n8n n8n --version     # <OLD_VERSION>
```

Executions that ran after the backup are lost from n8n (external side effects such as sheet rows and Telegram messages stay). Keep the time between the backup and the update short.

## Backlog (from log warnings, 3.4.5)

| Warning | Action | Status |
| --- | --- | --- |
| `WEBHOOK_URL` is deprecated | Renamed to `N8N_WEBHOOK_URL` in `docker-compose.yml` | Done 2026-12-08 |
| Postgres 16 is outside the supported range | Upgrade to Postgres 17 (major upgrade: dump, new volume, restore) | Planned |
| Internal task runner mode is deprecated | Move to an external task runner container | Planned |

## Update log

| Date | From → To | Result | Rollback tested |
| --- | --- | --- | --- |
| 2026-12-08 | 3.4.4 → 3.4.5 | OK, lead webhook test passed | Yes, about 2 min |
