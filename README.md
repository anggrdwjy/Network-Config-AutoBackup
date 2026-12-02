## netconfd — Network Config Backup 

Backup `running-config` from Cisco, Juniper, Aruba, Huawei, MikroTik, Fortinet.
Runs once, or continuously as a daemon (background / systemd). Recommended create new VM for backup configuration all system.

Inventory from CSV, credentials from `.env`. Passwords inside the saved config are sanitized **before** the file is written.

## First Setup

```bash
sudo apt install sshpass
# [WARN] sshpass not found - password auth may fail. Install: apt install sshpass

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

## Structure Data

```
/opt/netconfd/                 # netconfd HOME, all config & output live here
├── netconfd                   # main application file
├── .env                       # active config (created from .env.example)
├── .env.example               # template, for reference
├── inventory.csv              # active device list
├── backups/                   # backup output, created automatically
├── logs/                      # daemon log, created automatically
└── netconfd.pid               # daemon PID, created on start, removed on stop

/usr/local/bin/netconfd        # symlink -> /opt/netconfd/netconfd
/etc/systemd/system/netconfd.service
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

Old backups are auto-deleted after `RETENTION_DAYS` (default `30`). Set `RETENTION_DAYS=0` to keep everything. Recommended manual backup to path new directory .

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

What is masked:

- Cisco / Aruba: `enable secret/password`, `username ... password/secret`, `snmp-server community`, `key-string`, `tacacs/radius key`, `crypto isakmp key`
- Juniper: `encrypted-password`, `plain-text-password`, `pre-shared-key`, `snmp community`
- Huawei: `local-user ... password cipher`, `super password cipher`, `snmp-agent community`, `snmp-agent usm-user ... authkey/privkey`
- MikroTik: `password=`, `secret=`, `wpa-pre-shared-key=`, `psk=` (inline, other fields on same line kept)
- FortiGate: `set password/passwd/private-key/psksecret/community`
- PEM blocks: `-----BEGIN PRIVATE KEY-----` / `-----BEGIN CERTIFICATE-----` content replaced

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

## Support

* [:octocat: Follow me on GitHub](https://github.com/anggrdwjy)
* [🔔 Subscribe me on Youtube](https://www.youtube.com/@anggarda.wijaya)

## License

This project is licensed under the **MIT License**—it is free to use, modify, and distribute, including for commercial purposes, as long as you include the copyright notice and this license.

See the full file at [`LICENSE`](LICENSE).
