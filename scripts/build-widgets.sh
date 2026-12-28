#!/bin/bash
# Builds the widget extension, unsigned, and prints where it is.
# Uses Xcode because SwiftPM does not generate the data that the "Edit Widget" screen needs.
set -euo pipefail
cd "$(dirname "$0")/.."
LOG="${1:-/dev/null}"
xcodebuild -project Widgets/MacMonitorWidgets.xcodeproj -scheme MacMonitorWidgets -configuration Release \
  -destination 'platform=macOS,arch=arm64' -derivedDataPath .build/widgets build >"$LOG" 2>&1
echo "$PWD/.build/widgets/Build/Products/Release/MacMonitorWidgets.appex"
