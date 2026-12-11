#!/bin/bash
# Fails the build when an NSLocalizedString key is badly formed or missing from Localizable.xcstrings.
# Warns (without failing) when a catalog entry isn't fully translated (every language the catalog holds, state
# "translated" or "machine_translated"), in Localizable.xcstrings or in Purgio/Resources/InfoPlist.xcstrings
# (the permission prompts and the app's name). At runtime a missing translation falls back to English, the
# development language, so an unfinished language never blocks a build.
# The catalogs are the source of every string: edit them in Xcode (or have the Xcode agent fill them in).
# Runs as the "Localization check" build phase of the Purgio target, before Sources.
# Usage: Scripts/localization-check.sh   (from anywhere; paths resolve from the repo root)

set -euo pipefail

ROOT="${SRCROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
cd "$ROOT"

CATALOG="Localizable.xcstrings"
INFO_PLIST_CATALOG="Purgio/Resources/InfoPlist.xcstrings"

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

# Localizable.xcstrings' keys, and one "path: key: problem" line per entry of either catalog that isn't fully translated.
python3 - "$TMP/keys.txt" "$TMP/untranslated.txt" "$CATALOG" "$INFO_PLIST_CATALOG" <<'PY'
import json, sys
keys_out, problems_out, paths = sys.argv[1], sys.argv[2], sys.argv[3:]
problems = []
app_languages = set()  # every catalog must hold every language Localizable.xcstrings (the first one) has
for index, path in enumerate(paths):
    catalog = json.load(open(path, encoding="utf-8"))
    strings = catalog.get("strings", {})
    if index == 0:
        open(keys_out, "w").write("\n".join(sorted(strings)) + "\n")
    languages = {catalog.get("sourceLanguage", "en")} | app_languages
    for entry in strings.values():
        languages.update(entry.get("localizations", {}).keys())
    app_languages |= languages
    for key in sorted(strings):
        locs = strings[key].get("localizations", {})
        for lang in sorted(languages):
            loc = locs.get(lang)
            if loc is None:
                problems.append(f"{path}: {key}: no {lang} value"); continue
            units = []
            if "stringUnit" in loc:
                units.append(("", loc["stringUnit"]))
            for kind, cases in loc.get("variations", {}).items():
                units += [(f" ({kind} {case})", v.get("stringUnit", {})) for case, v in cases.items()]
            if not units:
                problems.append(f"{path}: {key}: no {lang} value")
            for label, unit in units:
                if unit.get("state") not in ("translated", "machine_translated") or not unit.get("value"):
                    problems.append(f"{path}: {key}: {lang}{label} isn't translated")
open(problems_out, "w").write("".join(p + "\n" for p in problems))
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

warnings=0
while IFS= read -r problem; do
  [ -z "$problem" ] && continue
  echo "$ROOT/${problem%%: *}: warning: ${problem#*: }. Falls back to English until it's translated."
  warnings=$((warnings + 1))
done < "$TMP/untranslated.txt"
if [ "$warnings" -gt 0 ]; then
  echo "warning: $warnings untranslated catalog value(s); they show in English. See CLAUDE.md → Localization."
fi

if [ "$errors" -gt 0 ]; then
  echo "error: $errors localization problem(s). See CLAUDE.md → Localization."
  exit 1
fi
echo "Localization check passed ($(cut -d: -f3- "$TMP/uses.txt" | sort -u | wc -l | tr -d ' ') keys)."
