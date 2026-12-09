#!/bin/bash
# Seeds a simulator's photo library for PurgioUITests and grants Purgio full photo access.
# Usage: Scripts/seed-simulator-photos.sh <udid> [--fodder]
#
# Adds the committed fixtures in PurgioUITests/Fixtures/Media (made by Scripts/generate-ui-test-fixtures.py):
#   December 2025: 4 photos · November 2025: 20 photos, 2 screenshots, 1 video · October 2025: 40 photos
#   (the 2 screenshot PNGs import as plain photos: addmedia doesn't mark them as screenshots)
# Safe to run twice: a marker in the simulator's data folder records the seed, and a second run only grants access.
#   --fodder   add the 40 October 2025 photos again. The Delete All UI test moves one of them to Recently Deleted per
#              run; once 2025 drops under 50 photos its months collapse into one year row and the flows skip.
# Reset: `xcrun simctl erase <udid>` wipes the whole simulator (library, apps, marker). This script never runs it.
# Never creates a simulator. Uses $DEVELOPER_DIR if set.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
MEDIA="$ROOT/PurgioUITests/Fixtures/Media"
BUNDLE_ID="com.zeynepmuslim.purgio"

UDID="${1:-}"
MODE="${2:-}"
if [[ -z "$UDID" || ( -n "$MODE" && "$MODE" != "--fodder" ) ]]; then
  echo "usage: $0 <udid> [--fodder]   (udids: xcrun simctl list devices available)" >&2
  exit 2
fi

line="$(xcrun simctl list devices available | grep "($UDID)" || true)"
if [[ -z "$line" ]]; then
  echo "seed: no available simulator with udid $UDID" >&2
  exit 1
fi
name="$(sed -E 's/^ *(.*) \([0-9A-F-]+\) \(.*$/\1/' <<<"$line")"

if ! grep -q "(Booted)" <<<"$line"; then
  echo "seed: booting $name"
  xcrun simctl boot "$UDID"
fi
xcrun simctl bootstatus "$UDID" -b >/dev/null

MARKER="$HOME/Library/Developer/CoreSimulator/Devices/$UDID/data/purgio-ui-seed"

files=()
if [[ "$MODE" == "--fodder" ]]; then
  files=("$MEDIA"/2025-10-photo-*.jpg)
  echo "seed: adding ${#files[@]} October 2025 photos to $name"
  xcrun simctl addmedia "$UDID" "${files[@]}"
  echo "fodder $(date -u +%Y-%m-%dT%H:%M:%SZ) ${#files[@]}" >>"$MARKER"
elif [[ -f "$MARKER" ]]; then
  echo "seed: $name was already seeded ($(head -1 "$MARKER")); nothing added."
  echo "      --fodder adds 40 October 2025 photos; xcrun simctl erase $UDID resets the simulator (your call)."
else
  files=("$MEDIA"/*)
  echo "seed: adding ${#files[@]} files to $name: Dec 2025 4 photos; Nov 2025 20 photos, 2 screenshots, 1 video;"
  echo "      Oct 2025 40 photos"
  xcrun simctl addmedia "$UDID" "${files[@]}"
  echo "seeded $(date -u +%Y-%m-%dT%H:%M:%SZ) ${#files[@]}" >"$MARKER"
fi

xcrun simctl privacy "$UDID" grant photos "$BUNDLE_ID"
echo "seed: granted full photo access to $BUNDLE_ID on $name"
