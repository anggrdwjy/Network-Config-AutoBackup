#!/usr/bin/env bash
# install.sh - Install netconfd as a global app (no ./ needed)
# Run once:
#   sudo bash install.sh
# After that, from any directory:
#   netconfd status
#   netconfd start
#   netconfd run
set -e
SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="/opt/netconfd"
BIN_LINK="/usr/local/bin/netconfd"
SERVICE_FILE="/etc/systemd/system/netconfd.service"
if [[ $EUID -ne 0 ]]; then
  echo "[FAIL] Run as root: sudo bash install.sh"
  exit 1
fi
echo "[INFO] Source      : $SRC_DIR"
echo "[INFO] Install dir : $INSTALL_DIR"
echo "[INFO] Binary link : $BIN_LINK"
mkdir -p "$INSTALL_DIR"
mkdir -p "$INSTALL_DIR/backups" "$INSTALL_DIR/logs"
cp "$SRC_DIR/netconfd" "$INSTALL_DIR/netconfd"
chmod +x "$INSTALL_DIR/netconfd"
if [[ -f "$SRC_DIR/.env.example" ]]; then
  cp "$SRC_DIR/.env.example" "$INSTALL_DIR/.env.example"
fi
if [[ ! -f "$INSTALL_DIR/.env" && -f "$INSTALL_DIR/.env.example" ]]; then
  cp "$INSTALL_DIR/.env.example" "$INSTALL_DIR/.env"
  echo "[INFO] .env created from .env.example - edit it first: $INSTALL_DIR/.env"
else
  echo "[INFO] .env already exists, not overwritten: $INSTALL_DIR/.env"
fi
if [[ ! -f "$INSTALL_DIR/inventory.csv" && -f "$SRC_DIR/inventory.csv" ]]; then
  cp "$SRC_DIR/inventory.csv" "$INSTALL_DIR/inventory.csv"
else
  echo "[INFO] inventory.csv already exists, not overwritten: $INSTALL_DIR/inventory.csv"
fi
ln -sf "$INSTALL_DIR/netconfd" "$BIN_LINK"
chmod +x "$BIN_LINK"
if [[ -f "$SRC_DIR/netconfd.service" ]]; then
  cp "$SRC_DIR/netconfd.service" "$SERVICE_FILE"
  if command -v systemctl >/dev/null 2>&1; then
    systemctl daemon-reload
    echo "[INFO] systemd unit installed: $SERVICE_FILE"
    echo "[INFO] Enable with: systemctl enable --now netconfd"
  fi
fi
echo ""
echo "[SUCCESS] netconfd installed."
echo "[INFO] Check     : netconfd status"
echo "[INFO] Test     : netconfd --dry-run"
echo "[INFO] Daemon   : netconfd start"
echo "[INFO] Config   : $INSTALL_DIR/.env"
echo "[INFO] Inventory: $INSTALL_DIR/inventory.csv"
