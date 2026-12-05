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

## Stage 2 - Server and basic security

### 1. SSH key (on the local machine, Windows PowerShell)

```powershell
ssh-keygen -t ed25519 -C "n8n-vps"
```

- The private key never leaves the local machine and is never committed to Git.
- The key is protected with a passphrase stored in a password manager.
- This key is separate from any GitHub access.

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

File `/etc/ssh/sshd_config.d/00-hardening.conf` (the `00-` prefix makes it win over other drop-ins, because the first value found is used):

```
PasswordAuthentication no
PermitRootLogin no
PubkeyAuthentication yes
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
sudo ufw enable
sudo ufw status
```

Note: ports published by Docker bypass UFW. In this project only the reverse proxy publishes ports (80/443).

### 7. Automatic security updates

```bash
sudo apt install -y unattended-upgrades
sudo dpkg-reconfigure -plow unattended-upgrades
```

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
