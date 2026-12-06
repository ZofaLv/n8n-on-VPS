# n8n Workflows

Three sanitized workflows exported from the demo deployment. They contain no secrets: credentials, IDs and chat identifiers were replaced with placeholders.

| File | Purpose |
|---|---|
| `lead-intake.json` | Website form -> webhook -> Google Sheets row -> Telegram notification -> `{"status":"ok"}` response |
| `daily-report.json` | Every day at 09:00: reads the sheet, counts yesterday's leads, sends a summary to Telegram |
| `error-alert.json` | Error workflow: sends a Telegram alert (workflow, node, error, link) when another workflow fails |

All workflows are exported as **inactive**.

## Requirements

- A running n8n instance reachable over HTTPS (see `../deploy/` and `../docs/server-setup.md`).
- A Telegram bot token (from `@BotFather`) and the chat id of the recipient.
- A Google account with a spreadsheet and a Google Sheets OAuth client (redirect URI: `https://<N8N_HOST>/rest/oauth2-credential/callback`).

Google Sheet: first row (headers), exactly:

```
date | name | email | message | status
```

## Import and setup

1. In n8n: **Workflows -> Import from file**, import the three JSON files.
2. Create credentials (Credentials -> Create credential):
   - **Telegram API**: bot token.
   - **Google Sheets OAuth2 API**: client id and secret, then "Sign in with Google".
   - **Header Auth**: header name `X-Webhook-Secret`, value = a random secret (store it in a password manager).
3. Replace the placeholders in the nodes:
   - `<TELEGRAM_CHAT_ID>` in every Telegram node.
   - `<GOOGLE_SHEET_ID>` and `<SHEET_GID>` in the Google Sheets nodes (select the document and sheet from the list instead if you prefer).
4. Select the credentials in each node (Telegram, Google Sheets, and Header Auth in the `Webhook` node).
5. In `Lead intake` and `Daily report`: **Settings -> Error Workflow -> Error alert**.
6. Activate the workflows (`Lead intake`, `Daily report`, `Error alert`).

## Testing

`lead-intake` (production URL, replace the host and the secret):

```powershell
$h = @{ "X-Webhook-Secret" = "<SECRET>" }
Invoke-RestMethod -Method Post -Uri https://<N8N_HOST>/webhook/lead -Headers $h `
  -ContentType "application/json" `
  -Body '{"name":"Test User","email":"test@example.com","message":"Hello"}'
```

Expected: response `status: ok`, a new row in the sheet, a Telegram message.
A request without the header must be rejected (403).

`daily-report`: use **Execute workflow**. To count today's leads while testing, temporarily change `days: 1` to `days: 0` in the Code node and restore it afterwards.

`error-alert`: the error workflow only runs for production (non-manual) executions. Temporarily add a Code node that throws an error to `lead-intake`, send a production request, and check the Telegram alert. Remove the node afterwards.

## Notes

- n8n exports credential names and IDs but never their secret values; this repository additionally removes the names and IDs.
- Keep the real webhook secret and the production webhook URL out of the repository.
