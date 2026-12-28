#!/bin/bash
# Tests, builds, signs and installs Mac Monitor in /Applications. Run it again to update.
# There is only one copy of the app on the Mac: it is put together in a temporary folder, and the old one
# leaves only after the new one passes the tests.
#
# Needs Xcode. With a (free) Apple Development certificate, everything is installed;
# without one, the app is installed without the Apple widgets.
# Several certificates? Choose with: MACMONITOR_IDENTITY="<name or hash>" scripts/install.sh
set -euo pipefail
cd "$(dirname "$0")/.."

BUNDLE_ID="local.macmonitor"
DEST="/Applications/MacMonitor.app"
RUNNING="^$DEST/Contents/MacOS/MacMonitor"
STAGING=$(mktemp -d "${TMPDIR:-/tmp}/macmonitor-build.XXXXXX")
APP="$STAGING/MacMonitor.app"
trap 'rm -rf "$STAGING"' EXIT

fail() { echo "$1 Nothing was changed." >&2; exit 1; }
# The lines with errors or, if there are none, the end of the log.
show_errors() {
  local lines
  lines=$(grep -E "✘|error:" "$1" | cut -c1-300 | head -20 || true)
  echo "${lines:-$(tail -20 "$1" | cut -c1-300)}" >&2
}
is_running() { pgrep -U "$(id -u)" -f "$RUNNING" >/dev/null; }

[ "$(sw_vers -productVersion | cut -d. -f1)" -ge 26 ] || fail "Mac Monitor needs macOS 26 or later."
[ "$(sysctl -n hw.optional.arm64 2>/dev/null || echo 0)" = 1 ] || fail "Mac Monitor needs a Mac with Apple silicon (M1 or later)."
if ! xcodebuild -version >"$STAGING/xcode.log" 2>&1; then
  cat "$STAGING/xcode.log" >&2
  fail "Xcode is not ready. Install it from the App Store, open it once, and if needed run: sudo xcode-select -s /Applications/Xcode.app"
fi
[ -w /Applications ] || fail "This account cannot write to /Applications."
if [ -e "$DEST" ]; then
  installed=$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$DEST/Contents/Info.plist" 2>/dev/null || true)
  [ "$installed" = "$BUNDLE_ID" ] || fail "There is another app at $DEST (id: ${installed:-unknown})."
fi

# The widgets share a folder with the app, and macOS only opens it to the team that signed both.
TEAM=""
IDENTITY="${MACMONITOR_IDENTITY:-$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')}"
if [ -n "$IDENTITY" ]; then
  cp /usr/bin/true "$STAGING/probe"
  codesign --force --sign "$IDENTITY" "$STAGING/probe" 2>"$STAGING/sign.log" || fail "Could not sign with the certificate: $(tail -1 "$STAGING/sign.log")."
  TEAM=$(codesign -dv "$STAGING/probe" 2>&1 | sed -n 's/^TeamIdentifier=//p')
  [[ "$TEAM" =~ ^[A-Z0-9]{10}$ ]] || TEAM=""
fi
WITH_WIDGETS=yes
if [ -z "$TEAM" ]; then
  WITH_WIDGETS=no
  echo "No Apple Development certificate: installing without the Apple widgets (the README shows how to get a free one)."
fi

echo "Testing..."
if ! swift test >"$STAGING/tests.log" 2>&1; then
  show_errors "$STAGING/tests.log"
  fail "The tests failed."
fi
echo "Building..."
if ! swift build -c release --product MacMonitor >"$STAGING/build.log" 2>&1; then
  show_errors "$STAGING/build.log"
  fail "The app did not build."
fi
BIN="$(swift build -c release --show-bin-path)/MacMonitor"

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/MacMonitor"
cp Support/Info.plist "$APP/Contents/Info.plist"
cp Support/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
# A new number on every install tells macOS that the widgets changed.
BUILD=$(date +%Y%m%d%H%M%S)
/usr/libexec/PlistBuddy -c "Set CFBundleVersion $BUILD" "$APP/Contents/Info.plist"

SIGN=(codesign --force --options runtime --sign "${IDENTITY:--}")
if [ "$WITH_WIDGETS" = yes ]; then
  if ! BUILT=$(scripts/build-widgets.sh "$STAGING/widgets.log"); then
    show_errors "$STAGING/widgets.log"
    fail "The widgets did not build."
  fi
  # Moved, not copied: another copy on disk would show up twice in the widget gallery.
  mkdir -p "$APP/Contents/PlugIns"
  mv "$BUILT" "$APP/Contents/PlugIns/"
  WIDGETS="$APP/Contents/PlugIns/MacMonitorWidgets.appex"
  /usr/libexec/PlistBuddy -c "Set CFBundleVersion $BUILD" "$WIDGETS/Contents/Info.plist"
  for plist in "$APP/Contents/Info.plist" "$WIDGETS/Contents/Info.plist"; do
    /usr/libexec/PlistBuddy -c "Add AppGroup string $TEAM.$BUNDLE_ID" "$plist"
  done
  sed "s/TEAM_ID/$TEAM/" Support/App.entitlements >"$STAGING/app.entitlements"
  sed "s/TEAM_ID/$TEAM/" Widgets/Widgets.entitlements >"$STAGING/widgets.entitlements"
  "${SIGN[@]}" --entitlements "$STAGING/widgets.entitlements" "$WIDGETS" 2>/dev/null || fail "Could not sign the widgets."
  "${SIGN[@]}" --entitlements "$STAGING/app.entitlements" "$APP" 2>/dev/null || fail "Could not sign the app."
else
  "${SIGN[@]}" "$APP" 2>/dev/null || fail "Could not sign the app."
fi
codesign --verify --strict --deep "$APP" || fail "The signature is not valid."

# Only the installed app; asks it to quit normally and waits up to 5 s.
if is_running; then
  pkill -U "$(id -u)" -f "$RUNNING" || true
  for _ in $(seq 50); do
    is_running || break
    sleep 0.1
  done
  if is_running; then fail "Mac Monitor did not quit (a message may be open). Close it and run this again."; fi
fi

if ! scripts/swap-app.sh "$APP" "$DEST"; then
  if [ -e "$DEST" ]; then
    open "$DEST"
    fail "The new version could not be copied. The previous one is still installed."
  fi
  fail "The app could not be copied to /Applications."
fi
open "$DEST"
echo "Installed and open: $DEST"
