#!/usr/bin/env bash
# Minimal: link only BOOT downloads as "{Name} _ {Id}.webm", prune by Id/missing source.
set -euo pipefail

VERBOSE=0; [[ "${1:-}" == "--verbose" ]] && VERBOSE=1

CFG="$HOME/homebrew/settings/SDH-AnimationChanger/config.json"
DL="$HOME/homebrew/data/SDH-AnimationChanger/downloads"

OUT="$HOME/.steam/root/config/uioverrides/movies"
[ -d "$(dirname "$OUT")" ] || OUT="$HOME/.local/share/Steam/config/uioverrides/movies"
mkdir -p "$OUT"

have(){ command -v "$1" >/dev/null 2>&1; }

have jq || { echo "jq required (sudo steamos-readonly disable; sudo pacman -S jq)"; exit 0; }

# --- Wait for a stable config (handles atomic save/rename) ---
read_stable_hash() {
  # Try up to 15 times over ~3s to get a readable, stable file hash
  local last="" cur="" i
  for i in $(seq 1 15); do
    if [ -f "$CFG" ]; then
      cur="$(sha256sum "$CFG" 2>/dev/null | awk '{print $1}' || true)"
      if [ -n "$cur" ]; then
        if [ "$cur" = "$last" ]; then
          echo "$cur"; return 0
        fi
        last="$cur"
      fi
    fi
    sleep 0.2
  done
  echo ""; return 1
}

mkdir -p "$HOME/.cache"
STATE="$HOME/.cache/anim-boot-sync.state"
CUR_HASH="$(read_stable_hash || true)"

# If we couldn't read the file (being replaced?), just noop successfully
if [ -z "${CUR_HASH:-}" ]; then
  [ "$VERBOSE" -eq 1 ] && echo "[debounce] config not stable; skipping"
  exit 0
fi

# Debounce by content hash
if [ -f "$STATE" ]; then
  PREV_HASH="$(cut -d' ' -f1 "$STATE" 2>/dev/null || true)"
  if [ "$CUR_HASH" = "$PREV_HASH" ]; then
    [ "$VERBOSE" -eq 1 ] && echo "[debounce] unchanged; skipping"
    exit 0
  fi
fi

# allow: letters, numbers, space, . _ - ( ) [ ] '
sanitize_name() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"; s="${s%"${s##*[![:space:]]}"}"
  s="${s//\//-}"
  s="$(printf '%s' "$s" | tr -cd "[:alnum:][:space:]._\-()\[\]\'")"
  s="$(printf '%s' "$s" | sed -E 's/[[:space:]]+/ /g')"
  [ -z "$s" ] && s="MissingName"
  printf '%s' "$s"
}

# Collect desired (Id -> {src path, name})
declare -A WANT_SRC
declare -A WANT_NAME
while IFS=$'\t' read -r id rawname; do
  src="$(ls "$DL/$id".webm "$DL/$id".WEBM 2>/dev/null | head -n1 || true)"
  WANT_SRC["$id"]="$src"
  WANT_NAME["$id"]="$(sanitize_name "${rawname:-MissingName}")"
done < <(jq -r '.downloads[]? | select(.target=="boot") | [.id, (.name // .title // .display_name // "MissingName")] | @tsv' "$CFG")

# Create/update desired links
for id in "${!WANT_NAME[@]}"; do
  src="${WANT_SRC[$id]}"
  name="${WANT_NAME[$id]}"
  dst="$OUT/${name} _ ${id}.webm"
  if [ -n "$src" ] && [ -f "$src" ]; then
    ln -sfn "$src" "$dst"
    [ "$VERBOSE" -eq 1 ] && echo "[link] $(basename "$src") -> $(basename "$dst")"
  else
    # Source missing → remove existing link for this id
    for cur in "$OUT"/*" _ ${id}.webm"; do
      [ -e "$cur" ] && { rm -f "$cur"; [ "$VERBOSE" -eq 1 ] && echo "[remove-missing] $(basename "$cur")"; }
    done
  fi
done

# Prune links for ids no longer present in config
shopt -s nullglob
for cur in "$OUT"/*" _ "*.webm; do
  base="$(basename "$cur")"
  id_guess="${base##* _ }"; id_guess="${id_guess%.webm}"
  if [[ -n "$id_guess" && -z "${WANT_NAME[$id_guess]+x}" ]]; then
    rm -f "$cur"
    [ "$VERBOSE" -eq 1 ] && echo "[remove-stale] $base"
  fi
done

# Commit hash after a successful sync
echo "$CUR_HASH $(date -Is)" > "$STATE"
[ "$VERBOSE" -eq 1 ] && echo "Done. Output: $OUT"
