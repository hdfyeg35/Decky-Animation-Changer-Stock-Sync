#!/usr/bin/env bash
set -euo pipefail

# --- Paths we installed to ---
SCRIPT_DST="$HOME/.local/bin/anim_boot_sync.sh"
SERVICE_DST="$HOME/.config/systemd/user/anim-boot-sync.service"
PATH_DST="$HOME/.config/systemd/user/anim-boot-sync.path"
STATE="$HOME/.cache/anim-boot-sync.state"

# Steam overrides output dir (Valve vs Flatpak path)
OUT="$HOME/.steam/root/config/uioverrides/movies"
[ -d "$(dirname "$OUT")" ] || OUT="$HOME/.local/share/Steam/config/uioverrides/movies"

# Decky AnimationChanger downloads dir
DL="$HOME/homebrew/data/SDH-AnimationChanger/downloads"

need(){ command -v "$1" >/dev/null 2>&1; }

echo "[1/5] Requesting sudo so we can disable linger…"
if ! need sudo; then
  HAVE_SUDO=0
else
  if sudo -v; then
    HAVE_SUDO=1
  else
    HAVE_SUDO=0
  fi
fi

if [ "$HAVE_SUDO" -eq 0 ]; then
  cat <<'EOT'

⚠️ Sudo was not granted. No changes were made.

To uninstall manually, run these commands in Desktop Mode → Konsole:

# 1) Stop and disable the watcher
systemctl --user disable --now anim-boot-sync.path 2>/dev/null || true
systemctl --user reset-failed anim-boot-sync.service 2>/dev/null || true

# 2) Remove managed symlinks (only those that point into AnimationChanger downloads)
OUT="$HOME/.steam/root/config/uioverrides/movies"
[ -d "$(dirname "$OUT")" ] || OUT="$HOME/.local/share/Steam/config/uioverrides/movies"
DL="$HOME/homebrew/data/SDH-AnimationChanger/downloads"
shopt -s nullglob
if [ -d "$OUT" ]; then
  for link in "$OUT"/*" _ "*.webm; do
    if [ -L "$link" ]; then
      target="$(readlink "$link" 2>/dev/null || true)"
      abs="$(readlink -f "$link" 2>/dev/null || true)"
      if [[ "$target" == "$DL/"* || "$abs" == "$DL/"* ]]; then
        rm -f "$link"
        echo "removed: $(basename "$link")"
      fi
    fi
  done
fi

# 3) Remove installed files
rm -f "$HOME/.config/systemd/user/anim-boot-sync.service"
rm -f "$HOME/.config/systemd/user/anim-boot-sync.path"
rm -f "$HOME/.local/bin/anim_boot_sync.sh"
rm -f "$HOME/.cache/anim-boot-sync.state"

# 4) Reload user systemd
systemctl --user daemon-reload

# 5) (Recommended) disable linger so user units don't run at boot
sudo loginctl disable-linger "$USER"

EOT
  exit 0
fi

echo "[2/5] Stop + disable watcher…"
systemctl --user disable --now anim-boot-sync.path 2>/dev/null || true
systemctl --user reset-failed anim-boot-sync.service 2>/dev/null || true

echo "[3/5] Remove managed symlinks…"
shopt -s nullglob
if [ -d "$OUT" ]; then
  for link in "$OUT"/*" _ "*.webm; do
    if [ -L "$link" ]; then
      target="$(readlink "$link" 2>/dev/null || true)"
      abs="$(readlink -f "$link" 2>/dev/null || true)"
      if [[ "$target" == "$DL/"* || "$abs" == "$DL/"* ]]; then
        rm -f "$link"
        echo " - removed: $(basename "$link")"
      fi
    fi
  done
fi
rm -f "$STATE"

echo "[4/5] Remove installed files and reload user systemd…"
rm -f "$SERVICE_DST" "$PATH_DST" "$SCRIPT_DST"
systemctl --user daemon-reload

echo "[5/5] Disable linger for $USER…"
sudo loginctl disable-linger "$USER" || true

echo "✅ Uninstalled."
