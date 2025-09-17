#!/usr/bin/env bash
set -euo pipefail

# ---- Config (flat repo layout) ---------------------------------------------
SCRIPT_SRC="./anim_boot_sync.sh"
UNIT_SERVICE_SRC="./anim-boot-sync.service"
UNIT_PATH_SRC="./anim-boot-sync.path"

SCRIPT_DST="$HOME/.local/bin/anim_boot_sync.sh"
SERVICE_DST="$HOME/.config/systemd/user/anim-boot-sync.service"
PATH_DST="$HOME/.config/systemd/user/anim-boot-sync.path"
# ----------------------------------------------------------------------------

have(){ command -v "$1" >/dev/null 2>&1; }

echo "[1/6] Requesting sudo (to install jq if needed, and enable linger)…"
if ! have sudo || ! sudo -v; then
  cat <<'EOT'

⚠️ Sudo was not granted. No changes were made.

To install manually later:

# 1) (If jq missing) install jq
sudo steamos-readonly disable
sudo pacman-key --init
sudo pacman-key --populate archlinux holo jupiter
sudo pacman -Sy jq
sudo steamos-readonly enable

# 2) Install files
install -Dm644 ./anim_boot_sync.sh        "$HOME/.local/bin/anim_boot_sync.sh"
chmod +x "$HOME/.local/bin/anim_boot_sync.sh"
install -Dm644 ./anim-boot-sync.service   "$HOME/.config/systemd/user/anim-boot-sync.service"
install -Dm644 ./anim-boot-sync.path      "$HOME/.config/systemd/user/anim-boot-sync.path"

# 3) Enable watcher
systemctl --user daemon-reload
systemctl --user reset-failed anim-boot-sync.service >/dev/null 2>&1 || true
systemctl --user enable --now anim-boot-sync.path

# 4) Keep it alive in Game Mode
sudo loginctl enable-linger "$USER"

# 5) One-time sync (works once jq is present)
systemctl --user start anim-boot-sync.service

EOT
  exit 0
fi

echo "[2/6] jq check…"
HAS_JQ=1
if ! have jq; then
  HAS_JQ=0
  echo " - jq not found. Installing…"
  sudo steamos-readonly disable || true
  sudo rm -f /var/lib/pacman/db.lck >/dev/null 2>&1 || true
  # Try a straight install; if keyring blocks, init/populate and retry.
  if ! sudo pacman -Sy --noconfirm jq; then
    echo " - initializing keyring and retrying…"
    sudo pacman-key --init || true
    sudo pacman-key --populate archlinux holo jupiter || true
    sudo pacman -Sy --noconfirm jq
  fi
  sudo steamos-readonly enable || true
  HAS_JQ=1
else
  echo " - jq present ($(jq --version))"
fi

echo "[3/6] Installing files…"
install -Dm644 "$SCRIPT_SRC"        "$SCRIPT_DST"
chmod +x "$SCRIPT_DST"
install -Dm644 "$UNIT_SERVICE_SRC"  "$SERVICE_DST"
install -Dm644 "$UNIT_PATH_SRC"     "$PATH_DST"

echo "[4/6] Enabling watcher…"
systemctl --user daemon-reload
systemctl --user reset-failed anim-boot-sync.service >/dev/null 2>&1 || true
systemctl --user enable --now anim-boot-sync.path

echo "[5/6] Enabling linger (reliable in Game Mode/after reboot)…"
sudo loginctl enable-linger "$USER" || true

echo "[6/6] One-time sync…"
if [ "$HAS_JQ" -eq 1 ]; then
  "$SCRIPT_DST" --verbose || true
  echo " - initial sync complete."
else
  echo " - jq still missing; initial sync skipped."
fi

echo "Logs: journalctl --user -u anim-boot-sync.service -f"

echo "✅ Installed."
