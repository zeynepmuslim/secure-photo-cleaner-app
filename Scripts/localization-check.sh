#!/bin/bash
# Fails the build when an NSLocalizedString key is badly formed or missing from Localizable.xcstrings, or when a
# catalog entry isn't fully translated (every language the catalog holds, state "translated").
# Localizable.xcstrings is the source of every string: edit it in Xcode (or have the Xcode agent fill it in).
# Runs as the "Localization check" build phase of the Purgio target, before Sources.
# Usage: Scripts/localization-check.sh   (from anywhere; paths resolve from the repo root)

set -euo pipefail

ROOT="${SRCROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$ROOT"

CATALOG="Localizable.xcstrings"

# Keys used only by #Preview code that have no catalog entry yet. Previews show the raw key; that's fine.
# Remove a key from here once it gets an entry. Never allowlist a key shown in the shipping UI.
ALLOWLIST=(
  filterCards.delete           # MonthStatItemView previews
  similarPhotos.gotIt          # DynamicGlassButton previews
)

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# file:line:key for every literal key, including calls split over several lines.
find Purgio StorageAnalysisWidget -name '*.swift' -type f -print0 \
  | xargs -0 perl -0777 -ne '
      while (/NSLocalizedString\(\s*"((?:[^"\\]|\\.)*)"/g) {
        my $key = $1; my $pos = $-[0];
        my $line = (substr($_, 0, $pos) =~ tr/\n//) + 1;
        print "$ARGV:$line:$key\n";
      }' > "$TMP/uses.txt"

# Catalog keys, and one line per entry that isn't fully translated ("key: problem").
python3 - "$CATALOG" "$TMP/keys.txt" "$TMP/untranslated.txt" <<'PY'
import json, sys
catalog = json.load(open(sys.argv[1], encoding="utf-8"))
strings = catalog.get("strings", {})
languages = {catalog.get("sourceLanguage", "en")}
for entry in strings.values():
    languages.update(entry.get("localizations", {}).keys())
problems = []
for key in sorted(strings):
    locs = strings[key].get("localizations", {})
    for lang in sorted(languages):
        loc = locs.get(lang)
        if loc is None:
            problems.append(f"{key}: no {lang} value"); continue
        units = []
        if "stringUnit" in loc:
            units.append(("", loc["stringUnit"]))
        for kind, cases in loc.get("variations", {}).items():
            units += [(f" ({kind} {case})", v.get("stringUnit", {})) for case, v in cases.items()]
        if not units:
            problems.append(f"{key}: no {lang} value")
        for label, unit in units:
            if unit.get("state") != "translated" or not unit.get("value"):
                problems.append(f"{key}: {lang}{label} isn't translated")
open(sys.argv[2], "w").write("\n".join(sorted(strings)) + "\n")
open(sys.argv[3], "w").write("".join(p + "\n" for p in problems))
PY
sort -u "$TMP/keys.txt" -o "$TMP/keys.txt"
printf '%s\n' "${ALLOWLIST[@]}" | sort -u > "$TMP/allow.txt"

errors=0
while IFS= read -r use; do
  file="${use%%:*}"; rest="${use#*:}"; line="${rest%%:*}"; key="${rest#*:}"
  # Interpolated keys can't be checked statically.
  if [[ "$key" == *'\('* ]]; then continue; fi
  if ! [[ "$key" =~ ^[a-zA-Z]+(\.[a-zA-Z0-9]+)+$ ]]; then
    echo "$ROOT/$file:$line: error: Localization key \"$key\" isn't a dotted route (<screen>.<camelCaseKey>)."
    errors=$((errors + 1)); continue
  fi
  if ! grep -qxF "$key" "$TMP/keys.txt" && ! grep -qxF "$key" "$TMP/allow.txt"; then
    echo "$ROOT/$file:$line: error: Localization key \"$key\" is missing from $CATALOG. Add it with every language's value (en, tr)."
    errors=$((errors + 1))
  fi
done < "$TMP/uses.txt"

while IFS= read -r problem; do
  [ -z "$problem" ] && continue
  echo "$ROOT/$CATALOG: error: $problem. Translate a language completely or not at all."
  errors=$((errors + 1))
done < "$TMP/untranslated.txt"

if [ "$errors" -gt 0 ]; then
  echo "error: $errors localization problem(s). See CLAUDE.md → Localization."
  exit 1
fi
echo "Localization check passed ($(cut -d: -f3- "$TMP/uses.txt" | sort -u | wc -l | tr -d ' ') keys)."
