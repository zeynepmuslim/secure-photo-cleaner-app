#!/bin/bash
# Records, verifies or compares the snapshot tests (PurgioTests/SnapshotTests) against local references.
# Usage: Scripts/snapshots.sh record|verify [extra xcodebuild arguments]   (from anywhere)
#        Scripts/snapshots.sh diff
#
# References live in TestSnapshots/ at the repo root, which git ignores: they stay on this machine.
# Workflow for a UI change:
#   1. Before changing anything (a clean tree, or on main): Scripts/snapshots.sh record
#   2. Make the change, then:                              Scripts/snapshots.sh verify
#   3. If it fails:                                        Scripts/snapshots.sh diff
#   A failure is either a bug or the change you meant. Keep what you meant with `record`.
# `record` re-records every reference (the recording run fails on purpose), then runs `verify` once, so a
# reference that doesn't come out the same twice shows up right away.
# `diff` runs no tests: it builds TestSnapshots/Diff/index.html (reference, new render and their difference, side by
# side, for every failure of the last run) and opens it. It reads TestSnapshots/Failures/, which the suite empties at
# the start of every run and fills with that run's failing renders, from this script or from Xcode alike.
# SNAPSHOTS_NO_OPEN=1 builds the page without opening it.
#
# Xcode: $DEVELOPER_DIR if set, else the first of /Applications/Xcode.app and /Applications/Xcode-beta.app.
# Simulator: $PURGIO_SNAPSHOT_DESTINATION if set (an xcodebuild -destination value, e.g. 'id=<udid>' for the
# iPhone Duo), else the iPhone 18 Pro Max (SnapshotDevice.iPhoneName). On the Duo, run it once folded (cover) and once
# unfolded upright (inner display); views are snapshotted on the iPhone only. Never creates a simulator.
# References are English: the run always passes -testLanguage en -testRegion US.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

REFERENCES="$ROOT/TestSnapshots/SnapshotTests"
# The last run's failing renders (SnapshotTests.failureDirectory)
FAILURES="$ROOT/TestSnapshots/Failures"
DIFF_PAGE="$ROOT/TestSnapshots/Diff"

MODE="${1:-}"
if [[ "$MODE" != "record" && "$MODE" != "verify" && "$MODE" != "diff" ]]; then
  echo "usage: $0 record|verify [extra xcodebuild arguments]" >&2
  echo "       $0 diff" >&2
  exit 2
fi
shift

# MARK: - diff

# Prints the failing renders of the last run, one path per line.
failing_renders() {
  # No folder yet (no run, or no failure since the last run started): nothing to print, not an error
  [[ -d "$FAILURES" ]] || return 0
  find "$FAILURES" -type f \( -name '*.png' -o -name '*.jpg' \) 2>/dev/null | sort
}

build_diff_page() {
  local renders
  renders="$(failing_renders)"
  if [[ -z "$renders" ]]; then
    echo "snapshots.sh: no failing renders found (run verify first, or the last run passed)"
    exit 0
  fi

  rm -rf "$DIFF_PAGE"
  mkdir -p "$DIFF_PAGE/images"
  local page="$DIFF_PAGE/index.html"
  local count=0

  cat > "$page" <<'HTML'
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Snapshot failures</title>
<style>
  :root { color-scheme: light dark; font: 13px -apple-system, system-ui, sans-serif; }
  body { margin: 24px; background: Canvas; color: CanvasText; }
  h1 { font-size: 20px; margin: 0 0 4px; }
  p.hint { margin: 0 0 24px; opacity: .7; }
  section { margin-bottom: 40px; }
  h2 { font: 600 14px ui-monospace, monospace; margin: 0 0 8px; }
  .row { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)); gap: 16px; align-items: start; }
  figure { margin: 0; }
  figcaption { margin-bottom: 6px; opacity: .7; }
  img { display: block; width: 100%; height: auto; border: 1px solid #8884; }
  .stack { position: relative; }
  .stack img + img { position: absolute; inset: 0; mix-blend-mode: difference; }
  .stack:hover img + img { mix-blend-mode: normal; }
  .missing { padding: 24px; border: 1px dashed #8888; text-align: center; opacity: .7; }
</style>
</head>
<body>
<h1>Snapshot failures</h1>
<p class="hint">Difference: black is unchanged, anything bright changed. Hover it to flip to the new render.
Keep a change you meant with <code>Scripts/snapshots.sh record</code>.</p>
HTML

  while IFS= read -r render; do
    local name ext base reference
    name="$(basename "$render")"
    ext="${name##*.}"
    base="${name%.*}"
    reference="$REFERENCES/$name"
    cp "$render" "$DIFF_PAGE/images/$base.new.$ext"
    {
      echo "<section>"
      echo "<h2>$name</h2>"
      echo "<div class=\"row\">"
      if [[ -f "$reference" ]]; then
        cp "$reference" "$DIFF_PAGE/images/$base.reference.$ext"
        echo "<figure><figcaption>Reference</figcaption><img src=\"images/$base.reference.$ext\"></figure>"
        echo "<figure><figcaption>New</figcaption><img src=\"images/$base.new.$ext\"></figure>"
        echo "<figure><figcaption>Difference</figcaption><div class=\"stack\">"
        echo "<img src=\"images/$base.reference.$ext\"><img src=\"images/$base.new.$ext\"></div></figure>"
      else
        echo "<figure><figcaption>Reference</figcaption><div class=\"missing\">No reference yet</div></figure>"
        echo "<figure><figcaption>New</figcaption><img src=\"images/$base.new.$ext\"></figure>"
      fi
      echo "</div>"
      echo "</section>"
    } >> "$page"
    count=$((count + 1))
  done <<< "$renders"

  echo "</body></html>" >> "$page"
  echo "snapshots.sh: $count failing snapshots in $page"
  [[ -n "${SNAPSHOTS_NO_OPEN:-}" ]] || open "$page"
}

if [[ "$MODE" == "diff" ]]; then
  build_diff_page
  exit 0
fi

# MARK: - record / verify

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
  echo "snapshots.sh: compare them with Scripts/snapshots.sh diff" >&2
  exit $status
fi
