# netconfd — Network Config Backup Daemon

Backup `running-config` from Cisco, Juniper, Aruba, Huawei, MikroTik, Fortinet.
Runs once, or continuously as a daemon (background / systemd).

Inventory from CSV, credentials from `.env`. Passwords inside the saved config are sanitized **before** the file is written.

## Files

| File | Purpose |
|---|---|
| `netconfd` | Main app — one-shot + daemon (bash, no Python needed). Installed at `/usr/local/bin/netconfd` -> `/opt/netconfd/netconfd` |
| `install.sh` | Installer — copies app to `/opt/netconfd`, creates `/usr/local/bin/netconfd` symlink, installs systemd unit |
| `netconfd.service` | systemd unit for daemon mode |
| `.env` | Credentials + daemon settings (copy from `.env.example`, never commit) |
| `.env.example` | Template for `.env` |
| `inventory.csv` | `hostname,ip,type,port` |
| `backups/<YYYYMMDD_HHMMSS>/` | Output per backup cycle |
| `logs/netconfd.log` | Daemon log (when started with `start` / systemd) |

## Install (once, so you can call `netconfd` without `./`)

```bash
# From the downloaded / repo folder:
sudo bash install.sh
```

`install.sh` will:

- Copy `netconfd` to `/opt/netconfd/netconfd`
- Create symlink `/usr/local/bin/netconfd` -> `/opt/netconfd/netconfd`
- Copy `.env.example` / `inventory.csv` to `/opt/netconfd/` if they do not exist yet (never overwrites existing ones)
- Install `netconfd.service` to `/etc/systemd/system/` + `systemctl daemon-reload`

After install, run from any directory, without `./`:

```bash
netconfd status
netconfd --dry-run
netconfd start
```

> Without install, `netconfd` is not on PATH. Install is what turns it into a global app instead of a local script.

## Quick Start

```bash
sudo bash install.sh
# edit /opt/netconfd/.env: SSH_USER / SSH_PASS
# edit /opt/netconfd/inventory.csv

# Dry run (port check only)
netconfd --dry-run

# Backup once
netconfd run

# Run as daemon in background
netconfd start
netconfd status
```

## Daemon

### Option A — Manual background (no systemd)

```bash
netconfd start     # start daemon in background (nohup)
netconfd status    # RUNNING / STOPPED + PID
netconfd stop      # stop daemon
netconfd restart   # stop + start
```

Daemon loop:

```
backup -> sleep BACKUP_INTERVAL -> backup -> sleep ...
```

Default `BACKUP_INTERVAL=86400` (24 hours). Change in `.env`:

```bash
BACKUP_INTERVAL=3600   # every 1 hour
BACKUP_INTERVAL=604800 # every 7 days
```

Or for one run without editing `.env`:

```bash
BACKUP_INTERVAL=3600 netconfd start
```

Logs:

```bash
tail -f logs/netconfd.log
# per-cycle log:
ls backups/<YYYYMMDD_HHMMSS>/backup.log
```

Reload `.env` without restart (daemon only):

```bash
kill -HUP $(cat netconfd.pid)
```

### Option B — systemd (recommended for VPS / server)

```bash
sudo bash install.sh
# edit /opt/netconfd/.env and /opt/netconfd/inventory.csv

sudo systemctl enable --now netconfd
sudo systemctl status netconfd
sudo journalctl -u netconfd -f
```

Stop / restart via systemd:

```bash
sudo systemctl stop netconfd
sudo systemctl restart netconfd
```

> Do not run `netconfd start` and systemd at the same time — they will both try to back up. Pick one.

## CLI

```bash
netconfd run              # backup once (default if no command)
netconfd daemon           # loop forever in foreground (for systemd)
netconfd start            # daemon in background
netconfd stop
netconfd restart
netconfd status
netconfd --dry-run        # inventory + port check only
netconfd --no-sanitize    # one run without sanitize (raw config)
netconfd --sanitize-file <file>  # test sanitize on one file, no SSH
netconfd --inventory custom.csv --backup-dir /data/backups run
netconfd --interval 3600 daemon
netconfd --help
```

## Inventory CSV

```csv
hostname,ip,type,port
cisco-r1,192.168.1.1,cisco,
juniper-mx1,192.168.1.2,juniper,
aruba-cx1,192.168.1.3,aruba,
huawei-ne1,192.168.1.4,huawei,
mikrotik-rb1,192.168.1.5,mikrotik,
fortigate-01,192.168.1.6,fortinet,
```

- 4th column `port` is optional. Empty = use `SSH_PORT` from `.env`.
- Lines starting with `#` and empty lines are skipped.
- `type` is case-insensitive.

Supported `type`:

- `cisco` / `ios` / `ios-xr`
- `juniper` / `junos`
- `aruba` / `aruba_cx` / `arubaos`
- `huawei` / `vrp`
- `mikrotik` / `routeros`
- `fortinet` / `fortigate`

## Commands per vendor

| Vendor | Command |
|---|---|
| Cisco | `show running-config` |
| Juniper | `show configuration \| display set \| no-more` |
| Aruba | `show running-config` |
| Huawei | `display current-configuration` |
| MikroTik | `/export compact` |
| Fortinet | `show full-configuration` |

Uses SSH exec (no TTY) so pager is disabled on most platforms.

## Output

```
backups/20261202_143000/
  cisco-r1_192.168.1.1.cfg
  juniper-mx1_192.168.1.2.cfg
  summary.csv
  backup.log
logs/netconfd.log
```

`summary.csv`: `hostname,ip,type,status,file,bytes,error`

Old backups are auto-deleted after `RETENTION_DAYS` (default `30`). Set `RETENTION_DAYS=0` to keep everything.

## .env

```bash
SSH_USER=admin
SSH_PASS=ChangeMe123!
SSH_PORT=22
SSH_TIMEOUT=60
MAX_RETRIES=1
# SSH_KEY_FILE=~/.ssh/id_rsa  # if set, key auth takes priority

INVENTORY_FILE=inventory.csv
BACKUP_DIR=backups
LOG_DIR=logs
PID_FILE=netconfd.pid

BACKUP_INTERVAL=86400  # seconds
RETENTION_DAYS=30

SANITIZE_PASSWORDS=true
SANITIZE_MODE=mask
```

See `.env.example` for full commented template.

## Dependencies

- `ssh` (openssh-client)
- `sshpass` (only for password auth) — `apt install sshpass`
- `perl` (for sanitize, usually pre-installed)

## Hide Passwords Inside Backup Config

By default, passwords/secrets inside the config are hidden **before** the file is saved.

```bash
# .env
SANITIZE_PASSWORDS=true
SANITIZE_MODE=mask   # or remove
```

| Mode | Result |
|---|---|
| `mask` (default) | Value replaced with `***REDACTED***`, line kept so config structure stays readable |
| `remove` | Whole line containing a secret is deleted |

Example — before:

```
enable secret 5 $1$abcd$xyz
username admin privilege 15 secret 5 $1$abcd$xyz
snmp-server community public RO
set password mysecret123
add name=user password=secret123
```

Example — after (`mask`):

```
enable secret 5 ***REDACTED***
username admin privilege 15 secret 5 ***REDACTED***
snmp-server community ***REDACTED*** RO
set password ***REDACTED***
add name=user password=***REDACTED***
```

What is masked:

- Cisco / Aruba: `enable secret/password`, `username ... password/secret`, `snmp-server community`, `key-string`, `tacacs/radius key`, `crypto isakmp key`
- Juniper: `encrypted-password`, `plain-text-password`, `pre-shared-key`, `snmp community`
- Huawei: `local-user ... password cipher`, `super password cipher`, `snmp-agent community`, `snmp-agent usm-user ... authkey/privkey`
- MikroTik: `password=`, `secret=`, `wpa-pre-shared-key=`, `psk=` (inline, other fields on same line kept)
- FortiGate: `set password/passwd/private-key/psksecret/community`
- PEM blocks: `-----BEGIN PRIVATE KEY-----` / `-----BEGIN CERTIFICATE-----` content replaced

Test sanitize on one file without SSH:

```bash
netconfd --sanitize-file backups/20261202_143000/cisco-r1_192.168.1.1.cfg
# or test with remove mode:
SANITIZE_MODE=remove netconfd --sanitize-file test.cfg
```

Disable for one run (raw config, passwords visible):

```bash
netconfd --no-sanitize run
```

Note: sanitized backup is safe to share / store, but cannot be restored as-is for the masked passwords — keep the original password in your password manager.

## Cron (alternative to daemon)

If you prefer cron over daemon mode, use `run` only:

```bash
# Daily 02:00
0 2 * * * netconfd run >> /opt/netconfd/logs/cron.log 2>&1
```

## Notes

- Exit code `0` = all OK, `2` = some FAILED (for `run`).
- Failed outputs are saved as `*.FAILED.txt` for debugging.
- For FortiGate, ensure the backup user has `read` permission on config.
- For MikroTik, ensure user has `read` + `sensitive` policy if you need passwords/keys in export.
- `StrictHostKeyChecking=no` is used so first-time hosts do not block the daemon. On a trusted LAN this is fine; for stricter setups, pre-populate `~/.ssh/known_hosts` and remove that option in `netconfd`.

## .gitignore (recommended)

```
.env
backups/
logs/
netconfd.pid
*.cfg
*.FAILED.txt
```
