#!/usr/bin/env bash
# Backup for the n8n stack (PostgreSQL dump + n8n data volume + config files).
# Run as the deploy user on the server. Not tested yet - first run is part of stage 5.
set -euo pipefail
umask 077   # backups contain secrets: files are readable only by the owner

PROJECT_DIR="${PROJECT_DIR:-$HOME/n8n}"
BACKUP_DIR="${BACKUP_DIR:-$HOME/backups}"
KEEP_DAYS="${KEEP_DAYS:-7}"
# Docker volume name = <compose project>_<volume>. Check with: docker volume ls
N8N_VOLUME="${N8N_VOLUME:-n8n_n8n_data}"

TS="$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP_DIR"
cd "$PROJECT_DIR"

echo "[$(date -Is)] backup started ($TS)"

# 1. PostgreSQL dump (credentials inside are encrypted by N8N_ENCRYPTION_KEY)
DB_FILE="$BACKUP_DIR/n8n-db-$TS.sql.gz"
docker compose exec -T postgres sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --clean --if-exists' | gzip > "$DB_FILE"
if [ ! -s "$DB_FILE" ] || [ "$(stat -c %s "$DB_FILE")" -lt 1000 ]; then
  echo "ERROR: database dump looks empty: $DB_FILE" >&2
  exit 1
fi

# 2. n8n data volume (read-only mount)
DATA_FILE="n8n-data-$TS.tar.gz"
# The container runs as root, so hand the file over to the current user and restrict it
docker run --rm -e DATA_FILE="$DATA_FILE" -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" \
  -v "$N8N_VOLUME":/data:ro -v "$BACKUP_DIR":/backup alpine \
  sh -c 'tar czf "/backup/$DATA_FILE" -C /data . && chown "$HOST_UID:$HOST_GID" "/backup/$DATA_FILE" && chmod 600 "/backup/$DATA_FILE"'

# 3. Config: .env (contains N8N_ENCRYPTION_KEY!), compose file, nginx site config
CONF_FILE="$BACKUP_DIR/n8n-config-$TS.tar.gz"
tar czf "$CONF_FILE" -C "$PROJECT_DIR" .env docker-compose.yml -C /etc/nginx/conf.d n8n.conf

# 4. Remove old backups
find "$BACKUP_DIR" -maxdepth 1 -type f -name 'n8n-*' -mtime +"$KEEP_DAYS" -delete

echo "[$(date -Is)] backup finished:"
ls -lh "$BACKUP_DIR"/*"$TS"*
