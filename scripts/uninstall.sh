#!/bin/bash
# Removes Mac Monitor. The settings stay, in case you install it again; --all removes them too.
set -euo pipefail

BUNDLE_ID="local.macmonitor"
DEST="${MACMONITOR_APP:-/Applications/MacMonitor.app}"
RUNNING="^$DEST/Contents/MacOS/MacMonitor"
[ $# -eq 0 ] || [ "$*" = "--all" ] || { echo "Usage: scripts/uninstall.sh [--all]" >&2; exit 2; }

GROUP=""
if [ -e "$DEST" ]; then
  installed=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$DEST/Contents/Info.plist" 2>/dev/null || true)
  if [ "$installed" != "$BUNDLE_ID" ]; then
    echo "The app at $DEST is not Mac Monitor. Nothing was removed." >&2
    exit 1
  fi
  GROUP=$(/usr/libexec/PlistBuddy -c 'Print AppGroup' "$DEST/Contents/Info.plist" 2>/dev/null || true)
  if pkill -U "$(id -u)" -f "$RUNNING"; then sleep 2; fi
  rm -rf "$DEST"
  echo "Removed: $DEST"
fi

if [ "${1:-}" = "--all" ]; then
  FOLDERS=("$HOME/Library/Application Support/MacMonitor" "$HOME/Library/Preferences/$BUNDLE_ID.plist")
  # Only a name in the expected format, so that a damaged app cannot point to another folder.
  if [[ "$GROUP" =~ ^[A-Z0-9]{10}\.local\.macmonitor$ ]]; then FOLDERS+=("$HOME/Library/Group Containers/$GROUP"); fi
  for folder in "${FOLDERS[@]}"; do
    [ -e "$folder" ] || continue
    if rm -rf "$folder" 2>/dev/null; then echo "Removed: $folder"; else echo "macOS did not allow removing: $folder (use Finder)" >&2; fi
  done
else
  echo "Your settings were kept. To remove them too, use --all."
fi
