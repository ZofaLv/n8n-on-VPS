#!/usr/bin/env bash
# Telegram alert when disk usage of / reaches THRESHOLD percent. Run hourly from cron.
set -euo pipefail
THRESHOLD="${THRESHOLD:-80}"
source "$HOME/.config/n8n-alert.env"   # TG_TOKEN=..., TG_CHAT_ID=...
USAGE="$(df --output=pcent / | tail -1 | tr -dc '0-9')"
if [ "$USAGE" -ge "$THRESHOLD" ]; then
  curl -s -o /dev/null --max-time 10 "https://api.telegram.org/bot${TG_TOKEN}/sendMessage" \
    --data-urlencode "chat_id=${TG_CHAT_ID}" \
    --data-urlencode "text=Disk alert on $(hostname): / is ${USAGE}% full (threshold ${THRESHOLD}%)"
fi
