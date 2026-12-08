#!/bin/bash
# Records or verifies the snapshot tests (PurgioTests/SnapshotTests) against local references.
# Usage: Scripts/snapshots.sh record|verify [extra xcodebuild arguments]   (from anywhere)
#
# References live in TestSnapshots/ at the repo root, which git ignores: they stay on this machine.
# Workflow for a UI change:
#   1. Before changing anything (a clean tree, or on main): Scripts/snapshots.sh record
#   2. Make the change, then:                              Scripts/snapshots.sh verify
#   A failure is either a bug or the change you meant; open the failure image xcodebuild names and decide.
# `record` re-records every reference (the recording run fails on purpose), then runs `verify` once, so a
# reference that doesn't come out the same twice shows up right away.
#
# Xcode: $DEVELOPER_DIR if set, else the first of /Applications/Xcode.app and /Applications/Xcode-beta.app.
# Simulator: $PURGIO_SNAPSHOT_DESTINATION if set (an xcodebuild -destination value, e.g. 'id=<udid>' for the
# iPhone Duo), else the iPhone 18 Pro Max (SnapshotDevice.iPhoneName). On the Duo, run it once folded (cover) and once
# unfolded upright (inner display); views are snapshotted on the iPhone only. Never creates a simulator.
# References are English: the run always passes -testLanguage en -testRegion US.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

MODE="${1:-}"
if [[ "$MODE" != "record" && "$MODE" != "verify" ]]; then
  echo "usage: $0 record|verify [extra xcodebuild arguments]" >&2
  exit 2
fi
shift

if [[ -z "${DEVELOPER_DIR:-}" ]]; then
  for app in /Applications/Xcode.app /Applications/Xcode-beta.app; do
    if [[ -d "$app/Contents/Developer" ]]; then
      DEVELOPER_DIR="$app/Contents/Developer"
      break
    fi
  done
fi
if [[ -z "${DEVELOPER_DIR:-}" ]]; then
  echo "snapshots.sh: no Xcode found in /Applications (set DEVELOPER_DIR)" >&2
  exit 1
fi
export DEVELOPER_DIR

DESTINATION="${PURGIO_SNAPSHOT_DESTINATION:-}"
if [[ -z "$DESTINATION" ]]; then
  name="iPhone 18 Pro Max"
  if ! xcrun simctl list devices available | grep -q "^ *$name ("; then
    echo "snapshots.sh: no $name simulator installed (set PURGIO_SNAPSHOT_DESTINATION)" >&2
    exit 1
  fi
  DESTINATION="platform=iOS Simulator,name=$name"
fi

REFERENCES="$ROOT/TestSnapshots/SnapshotTests"

run_tests() {
  xcodebuild test \
    -project Purgio.xcodeproj \
    -scheme Purgio \
    -destination "$DESTINATION" \
    -only-testing:PurgioTests/SnapshotTests \
    -testLanguage en \
    -testRegion US \
    "$@"
}

echo "snapshots.sh: $MODE, $DEVELOPER_DIR, $DESTINATION"

if [[ "$MODE" == "record" ]]; then
  if [[ -n "$(git status --porcelain -- Purgio)" ]]; then
    echo "snapshots.sh: warning: Purgio/ has uncommitted changes; the references will include them" >&2
  fi
  # Recording always fails (swift-snapshot-testing never lets a recording pass), so its exit status means nothing.
  TEST_RUNNER_SNAPSHOT_TESTING_RECORD=all run_tests "$@" || true
  count="$(find "$REFERENCES" -type f \( -name '*.png' -o -name '*.jpg' \) 2>/dev/null | wc -l | tr -d ' ')"
  echo "snapshots.sh: $count references in TestSnapshots; verifying them once"
fi

if run_tests "$@"; then
  echo "snapshots.sh: verify passed"
else
  status=$?
  echo "snapshots.sh: verify failed: a changed screen, or a reference missing for this device (it records it now; run verify again)" >&2
  exit $status
fi
