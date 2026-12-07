#!/bin/bash
# Runs PurgioTests on a simulator. Snapshot and UI tests are skipped.
# Usage: Scripts/test.sh [extra xcodebuild arguments]   (from anywhere; paths resolve from the repo root)
#
# Xcode: $DEVELOPER_DIR if set, else the first of /Applications/Xcode.app and /Applications/Xcode-beta.app.
# Simulator: $PURGIO_TEST_DESTINATION if set (an xcodebuild -destination value), else the first installed of
# iPhone 17 and iPhone Duo (newest iOS). Never creates a simulator.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [[ -z "${DEVELOPER_DIR:-}" ]]; then
  for app in /Applications/Xcode.app /Applications/Xcode-beta.app; do
    if [[ -d "$app/Contents/Developer" ]]; then
      DEVELOPER_DIR="$app/Contents/Developer"
      break
    fi
  done
fi
if [[ -z "${DEVELOPER_DIR:-}" ]]; then
  echo "test.sh: no Xcode found in /Applications (set DEVELOPER_DIR)" >&2
  exit 1
fi
export DEVELOPER_DIR

DESTINATION="${PURGIO_TEST_DESTINATION:-}"
if [[ -z "$DESTINATION" ]]; then
  available="$(xcrun simctl list devices available)"
  for name in "iPhone 17" "iPhone Duo"; do
    if grep -q "^ *$name (" <<<"$available"; then
      DESTINATION="platform=iOS Simulator,name=$name"
      break
    fi
  done
fi
if [[ -z "$DESTINATION" ]]; then
  echo "test.sh: no iPhone 17 or iPhone Duo simulator installed (set PURGIO_TEST_DESTINATION)" >&2
  exit 1
fi

echo "test.sh: $DEVELOPER_DIR, $DESTINATION"

xcodebuild test \
  -project Purgio.xcodeproj \
  -scheme Purgio \
  -destination "$DESTINATION" \
  -skip-testing:PurgioTests/SnapshotTests \
  -skip-testing:PurgioUITests \
  "$@"
