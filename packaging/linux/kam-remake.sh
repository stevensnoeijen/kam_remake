#!/usr/bin/env bash
# KaM Remake launcher for Linux (used as AppRun in the AppImage and as
# bin/kam-remake in the tar.gz).
#
# The game reads its data relative to its own executable, and it needs the
# original Knights and Merchants files, which we never ship. So on first start
# this script finds (or asks for) a KaM install, builds a game folder in
# $XDG_DATA_HOME/kam_remake/game out of symlinks to that install plus this
# package's own files, copies the binary there and starts it.
#
# Usage: kam-remake [--import PATH] [--reset] [game args...]
#   --import PATH  use this KaM folder or ZIP (also: KAM_SOURCE=PATH)
#   --reset        forget the remembered KaM folder and ask again
set -euo pipefail

HERE="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
# AppImage layout: $HERE/usr/...; tar.gz layout: $HERE/../ (bin/kam-remake)
if [ -d "$HERE/usr/share/kam_remake" ]; then
  PREFIX="$HERE/usr"
else
  PREFIX="$(cd "$HERE/.." && pwd)"
fi
PKG_SHARE="$PREFIX/share/kam_remake"
PKG_BIN="$PREFIX/bin/KaM_Remake"
PKG_LIB="$PREFIX/lib"

DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/kam_remake"
GAME_DIR="$DATA_HOME/game"
SOURCE_FILE="$DATA_HOME/source-path"
STAMP_FILE="$GAME_DIR/.kam-remake-stamp"
TITLE="KaM Remake"

log() { echo "kam-remake: $*" >&2; }

have_gui() { [ -n "${DISPLAY:-}${WAYLAND_DISPLAY:-}" ]; }

msg_error() {
  log "$1"
  if have_gui; then
    if command -v zenity >/dev/null; then zenity --error --title="$TITLE" --text="$1" 2>/dev/null || true
    elif command -v kdialog >/dev/null; then kdialog --title "$TITLE" --error "$1" 2>/dev/null || true
    fi
  fi
}

# A usable source folder holds data/defines/unit.dat. Accept the parent of a
# Steam/GOG layout too (".../Game/KAMRemake" or ".../Game/KAM").
resolve_source() {
  local d="$1" c
  for c in "$d" "$d/Game/KAMRemake" "$d/KAMRemake" "$d/Game/KAM" "$d/KAM"; do
    if [ -f "$c/data/defines/unit.dat" ]; then (cd "$c" && pwd); return 0; fi
  done
  return 1
}

# Unpack a ZIP into our data dir and return the folder inside it with the data.
import_zip() {
  local zip="$1" dest="$DATA_HOME/imported"
  rm -rf "$dest"; mkdir -p "$dest"
  if command -v unzip >/dev/null; then unzip -q "$zip" -d "$dest"
  elif command -v bsdtar >/dev/null; then bsdtar -xf "$zip" -C "$dest"
  elif command -v python3 >/dev/null; then python3 -m zipfile -e "$zip" "$dest"
  else msg_error "Can't unpack $zip: install unzip."; return 1; fi
  local f
  f="$(find "$dest" -type f -path '*/data/defines/unit.dat' | head -n1)"
  [ -n "$f" ] || return 1
  dirname "$(dirname "$(dirname "$f")")"
}

# Look in the usual Steam libraries (native, Flatpak, Snap) and Lutris/GOG dirs.
autodetect() {
  local roots=() r lib
  for r in "$HOME/.local/share/Steam" "$HOME/.steam/steam" \
           "$HOME/.var/app/com.valvesoftware.Steam/.local/share/Steam" \
           "$HOME/snap/steam/common/.local/share/Steam"; do
    [ -d "$r/steamapps" ] || continue
    roots+=("$r/steamapps/common")
    if [ -f "$r/steamapps/libraryfolders.vdf" ]; then
      while IFS= read -r lib; do roots+=("$lib/steamapps/common"); done < <(
        sed -n 's/^[[:space:]]*"path"[[:space:]]*"\(.*\)"/\1/p' "$r/steamapps/libraryfolders.vdf")
    fi
  done
  local base cand
  for base in "${roots[@]}"; do
    for cand in "$base"/Knights*[Mm]erchants*; do
      [ -d "$cand" ] && resolve_source "$cand" && return 0
    done
  done
  for cand in "$HOME"/Games/*[Kk]nights* "$HOME"/Games/*[Kk]a[Mm]* \
              "$HOME"/GOG\ Games/*[Kk]nights*; do
    [ -d "$cand" ] || continue
    resolve_source "$cand" && return 0
    # Lutris/Wine prefixes: look a few levels down.
    local f
    f="$(find "$cand" -maxdepth 6 -type f -path '*/data/defines/unit.dat' 2>/dev/null | head -n1)"
    [ -n "$f" ] && { dirname "$(dirname "$(dirname "$f")")"; return 0; }
  done
  return 1
}

ask_path() {
  local text="KaM Remake needs your own Knights and Merchants files.

Pick the folder of your KaM (or KaM Remake) install, for example the Steam folder
'Knights and Merchants Historical Version', or a ZIP of it.

They are linked into $DATA_HOME, nothing is changed in the original folder."
  if have_gui && command -v zenity >/dev/null; then
    local rc=0 btn
    btn="$(zenity --question --title="$TITLE" --width=480 --text="$text" \
      --ok-label="Choose folder" --extra-button="Choose ZIP" --cancel-label="Quit" 2>/dev/null)" || rc=$?
    if [ "$rc" = 0 ]; then
      zenity --file-selection --directory --title="Knights and Merchants folder" 2>/dev/null
    elif [ "$btn" = "Choose ZIP" ]; then
      zenity --file-selection --title="Knights and Merchants ZIP" \
        --file-filter="ZIP archives | *.zip *.ZIP" 2>/dev/null
    else
      return 1
    fi
  elif have_gui && command -v kdialog >/dev/null; then
    local rc=0
    kdialog --title "$TITLE" --yesnocancel "$text" --yes-label "Choose folder" --no-label "Choose ZIP" --cancel-label "Quit" 2>/dev/null || rc=$?
    case $rc in
      0) kdialog --title "Knights and Merchants folder" --getexistingdirectory "$HOME" 2>/dev/null ;;
      1) kdialog --title "Knights and Merchants ZIP" --getopenfilename "$HOME" "*.zip *.ZIP" 2>/dev/null ;;
      *) return 1 ;;
    esac
  elif [ -t 0 ] || [ -n "${KAM_FORCE_TTY:-}" ]; then
    echo "$text" >&2
    local p
    read -r -p "Path to the KaM folder or ZIP: " p || return 1
    printf '%s\n' "${p/#\~/$HOME}"
  else
    return 1
  fi
}

to_source() { # path (folder or zip) -> data folder
  local p="$1"
  if [ -f "$p" ] && [[ "${p,,}" == *.zip ]]; then import_zip "$p"; return; fi
  [ -d "$p" ] && resolve_source "$p"
}

# --- arguments ---
IMPORT="${KAM_SOURCE:-}"
while [ $# -gt 0 ]; do
  case "$1" in
    --import) IMPORT="${2:?--import needs a path}"; shift 2 ;;
    --reset) rm -f "$SOURCE_FILE"; shift ;;
    *) break ;;
  esac
done

mkdir -p "$DATA_HOME"
SRC=""
if [ -n "$IMPORT" ]; then
  SRC="$(to_source "$IMPORT")" || { msg_error "No Knights and Merchants data (data/defines/unit.dat) found in: $IMPORT"; exit 1; }
elif [ -f "$SOURCE_FILE" ] && SRC="$(resolve_source "$(cat "$SOURCE_FILE")")"; then
  :
elif SRC="$(autodetect)"; then
  log "found Knights and Merchants at $SRC"
else
  while :; do
    P="$(ask_path)" || { msg_error "No Knights and Merchants files chosen, KaM Remake can't start without them."; exit 1; }
    [ -n "$P" ] || continue
    if SRC="$(to_source "$P")"; then break; fi
    msg_error "No Knights and Merchants data (data/defines/unit.dat) found in: $P"
  done
fi
printf '%s\n' "$SRC" > "$SOURCE_FILE"

# --- (re)build the game folder when the source or this package changed ---
PKG_ID="$(stat -c '%s %Y' "$PKG_BIN") $(cat "$PKG_SHARE/VERSION" 2>/dev/null || true)"
WANT="$SRC|$PKG_ID"
if [ ! -f "$STAMP_FILE" ] || [ "$(cat "$STAMP_FILE")" != "$WANT" ]; then
  log "setting up $GAME_DIR"
  mkdir -p "$GAME_DIR"
  # Drop only our links: saves, logs and settings the game wrote stay.
  find "$GAME_DIR" -type l -delete
  cp -rs "$SRC"/. "$GAME_DIR"/
  # The remake's own files win. Copied, not linked: the AppImage mount path changes every run.
  cp -rf --remove-destination "$PKG_SHARE"/. "$GAME_DIR"/
  rm -f "$GAME_DIR/VERSION"
  # ParamStr(0) resolves symlinks, so the binary must really live here.
  cp -f "$PKG_BIN" "$GAME_DIR/KaM_Remake.tmp" && mv -f "$GAME_DIR/KaM_Remake.tmp" "$GAME_DIR/KaM_Remake"
  printf '%s\n' "$WANT" > "$STAMP_FILE"
fi

[ -d "$PKG_LIB" ] && export LD_LIBRARY_PATH="$PKG_LIB${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
cd "$GAME_DIR"
exec ./KaM_Remake "$@"
