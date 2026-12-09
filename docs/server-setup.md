# Server Setup

Step-by-step log of preparing the VPS for n8n. All commands were run on the server unless stated otherwise.
Placeholders: `<SERVER_IP>` is the server's public IPv4 address, `<KEY>` is the SSH key file name.

## Server

| Item | Value |
|---|---|
| Provider | Hostiko (VPS plan S) |
| Location | Warsaw, Poland |
| Resources | 2 vCPU, 3 GB RAM, 60 GB NVMe |
| OS | Ubuntu 24.04 LTS |
| Virtualization | KVM (checked with `hostnamectl`) |

> **New server or recovery?** For a new client follow stages 2 and 3 below. To rebuild an existing server after a loss, follow stage 2, then [backup-restore.md → Recovery on a new server](backup-restore.md#recovery-on-a-new-server) instead of stage 3: stage 3 generates new secrets, and the restored credentials only work with the original `N8N_ENCRYPTION_KEY`.

## Stage 2 - Server and basic security

Tested twice: first setup on 2026-12-05 and a full rebuild on 2026-12-09 (stage 2 took about 25 minutes).

### 1. SSH key (on the local machine, Windows PowerShell)

Skip if you already have a key for this server (for example when rebuilding it).

```powershell
ssh-keygen -t ed25519 -C "n8n-vps"
```

- The private key never leaves the local machine and is never committed to Git.
- The key is protected with a passphrase stored in a password manager.
- This key is separate from any GitHub access.
- If the provider can add an SSH key when installing the OS (Hostiko: **Спосіб входу → SSH-ключі**), paste the `.pub` content there. Root login then works with the key from the first minute.
- After reinstalling the OS on the same IP, remove the old host fingerprint first, otherwise SSH refuses to connect: `ssh-keygen -R <SERVER_IP>`. Do this only when you reinstalled the server yourself; otherwise the warning can mean a real attack.

### 2. Check virtualization

```bash
systemd-detect-virt
hostnamectl
```

Expected: `kvm`, so Docker is supported.

### 3. System updates

```bash
apt update && apt upgrade -y
reboot
```

On a fresh server `apt` may print `Waiting for cache lock` while the provider's first-boot upgrade or `unattended-upgrades` is running. Wait; do not delete lock files.

### 4. Non-root user with sudo and key login

```bash
adduser deploy
usermod -aG sudo deploy
mkdir -p /home/deploy/.ssh
nano /home/deploy/.ssh/authorized_keys     # paste the PUBLIC key (.pub), one line
chown -R deploy:deploy /home/deploy/.ssh
chmod 700 /home/deploy/.ssh
chmod 600 /home/deploy/.ssh/authorized_keys
```

Test from the local machine in a new window, before changing anything else:

```powershell
ssh -i $env:USERPROFILE\.ssh\<KEY> deploy@<SERVER_IP>
```

### 5. SSH hardening

Create `/etc/ssh/sshd_config.d/00-hardening.conf` (the `00-` prefix makes it win over the provider's drop-ins such as `50-cloud-init.conf`, because the first value found is used):

```bash
printf 'PasswordAuthentication no\nPermitRootLogin no\nPubkeyAuthentication yes\n' | sudo tee /etc/ssh/sshd_config.d/00-hardening.conf
```

```bash
sudo sshd -t              # must print nothing
sudo systemctl reload ssh
sudo sshd -T | grep -E "passwordauthentication|permitrootlogin"
```

Always verify login in a second terminal before closing the first one.

### 6. Firewall (UFW)

```bash
sudo ufw allow OpenSSH
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw show added          # must list OpenSSH before enabling
sudo ufw --force enable      # --force: no y/n prompt, so the block can be pasted at once
sudo ufw status
```

Note: ports published by Docker bypass UFW. In this project only the reverse proxy publishes ports (80/443).

### 7. Automatic security updates

```bash
sudo apt install -y unattended-upgrades
cat /etc/apt/apt.conf.d/20auto-upgrades     # both values "1"; Ubuntu cloud images usually have this already
```

If the file is missing: `sudo dpkg-reconfigure -plow unattended-upgrades` and answer **Yes**.

### 8. Docker (official repository)

```bash
sudo apt install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo $VERSION_CODENAME) stable" | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null
sudo apt update
sudo apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo usermod -aG docker deploy
```

Log out and in again, then verify:

```bash
docker --version
docker compose version
docker run --rm hello-world
```

Members of the `docker` group have effectively root access; only trusted users should be added.

## Lessons learned

- Paste multi-line commands in small blocks; a garbled paste can silently skip steps.
- When the SSH key is accepted, the client asks for the key passphrase, not the account password.
- Keyboard layout matters when typing a passphrase (it is not echoed).

## Stage 3 - n8n deployment (Docker Compose + nginx + HTTPS)

Placeholders: `<N8N_HOST>` is the public hostname (for example `workflows.example.com`).

### Architecture

```
Internet -> nginx (host, 80/443, TLS from certbot) -> 127.0.0.1:5678 -> n8n container -> postgres container
```

- Only nginx is reachable from outside (UFW allows 22, 80, 443).
- n8n is published on `127.0.0.1:5678` only, so Docker does not bypass the firewall.
- PostgreSQL has no published port at all.

### 1. DNS

Create an `A` record for `<N8N_HOST>` pointing to the server IP.
If the zone is on Cloudflare, set the record to **DNS only** (not proxied), so Let's Encrypt can reach the server and WebSockets are not affected.

Check from outside your network:

```bash
nslookup <N8N_HOST> 1.1.1.1
```

### 2. Project files on the server

```bash
mkdir -p ~/n8n && cd ~/n8n
# copy deploy/docker-compose.yml and deploy/env.example from the repository here
cp env.example .env
```

Fill in `.env` (never commit it). Generate secrets without printing them:

```bash
sed -i "s|^POSTGRES_PASSWORD=.*|POSTGRES_PASSWORD=$(openssl rand -hex 24)|" .env
sed -i "s|^N8N_ENCRYPTION_KEY=.*|N8N_ENCRYPTION_KEY=$(openssl rand -hex 32)|" .env
chmod 600 .env
```

Store both secrets in a password manager. Without `N8N_ENCRYPTION_KEY`, saved credentials cannot be restored from a backup.
Set `N8N_HOST=<N8N_HOST>` and `TIMEZONE` in `.env`.

### 3. Start n8n and PostgreSQL

```bash
docker compose up -d
docker compose ps
```

Expected: `n8n` is `Up`, `postgres` is `healthy`, and no "variable is not set" warnings.

### 4. nginx and HTTPS

```bash
sudo apt install -y nginx certbot python3-certbot-nginx
sudo nano /etc/nginx/conf.d/n8n.conf     # content: deploy/nginx/n8n.conf with the real hostname
sudo nginx -t
sudo systemctl reload nginx
sudo certbot --nginx -d <N8N_HOST>
sudo certbot renew --dry-run
```

The nginx config proxies to `127.0.0.1:5678`, forwards the `Upgrade`/`Connection` headers (WebSocket) and sets `X-Forwarded-*` headers. n8n runs with `N8N_PROXY_HOPS=1` and `N8N_WEBHOOK_URL=https://<N8N_HOST>/`.

### 5. First start

1. Open `https://<N8N_HOST>` and create the owner account.
2. Note the n8n version and pin it in `.env` (`N8N_VERSION=<x.y.z>`), then run `docker compose up -d`.
3. Reboot the server and confirm that everything comes back without manual steps:

```bash
sudo reboot
# after login
cd ~/n8n && docker compose ps
```

### Troubleshooting notes

| Symptom | Cause | Fix |
|---|---|---|
| `variable is not set` warnings, empty image tag | Values were edited in `.env.example`, there was no `.env` | Create `.env` from the example and fill it in; keep the example free of secrets |
| `nginx -t`: `unknown directive " "` | Non-breaking spaces came with the pasted text | `sudo sed -i 's/\xC2\xA0/ /g' /etc/nginx/conf.d/n8n.conf` |
| Browser: `ERR_SSL_UNRECOGNIZED_NAME_ALERT` while public DNS is correct | Split DNS: a local DNS server (AdGuard) answered with another internal host | Add a specific DNS rewrite for the hostname (see below) |
| `ssh` asks for the key passphrase repeatedly | Wrong passphrase or keyboard layout | Check the key with `ssh-keygen -y -f <key>` |

### Note on split DNS (home / office networks)

If the local network uses its own DNS server (AdGuard Home, Pi-hole, router DNS) with a wildcard rule such as `*.example.com -> internal host`, a new subdomain that should point to an external VPS resolves to the internal host instead. The public DNS can be correct while the local one is not.

How to detect it:

```bash
nslookup <N8N_HOST>             # uses the local DNS
nslookup <N8N_HOST> 1.1.1.1     # uses public DNS
```

If the answers differ, add an explicit rewrite for `<N8N_HOST>` in the local DNS (a specific name should take priority over a wildcard) and flush the client's DNS cache (`ipconfig /flushdns`).
The same check is useful when onboarding a client with a corporate network.

### Security reminders

- Never paste secrets, tokens or the contents of `.env` into chats, tickets or screenshots. If a secret was exposed, regenerate it before the first start.
- `.env.example` contains only placeholders; real values live only in `.env` on the server and in the password manager.
