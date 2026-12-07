#!/usr/bin/env python3
"""
Convert translations.csv to Localizable.xcstrings (Xcode String Catalog format).

Usage:
    python3 csv_to_xcstrings.py [--csv translations.csv] [--output Localizable.xcstrings]
"""

import argparse
import csv
import json
import os
import sys


def parse_args():
    parser = argparse.ArgumentParser(
        description="Convert translations CSV to Xcode .xcstrings JSON format."
    )
    parser.add_argument(
        "--csv",
        default="translations.csv",
        help="Path to the input CSV file (default: translations.csv)",
    )
    parser.add_argument(
        "--output",
        default="Localizable.xcstrings",
        help="Path to the output .xcstrings file (default: Localizable.xcstrings)",
    )
    return parser.parse_args()


PLURAL_CATEGORIES = ("zero", "one", "two", "few", "many", "other")


def detect_languages(headers):
    """Auto-detect language codes from CSV headers.

    Bare columns (not DEV_KEY) are static language columns.
    Columns like {lang}_{category} where category is a CLDR plural form
    also contribute their language code.
    """
    languages = set()
    for header in headers:
        if header == "DEV_KEY":
            continue
        # Check if this is a plural column like "en_one", "ar_few", etc.
        parts = header.rsplit("_", 1)
        if len(parts) == 2 and parts[1] in PLURAL_CATEGORIES:
            languages.add(parts[0])
        else:
            languages.add(header)
    return sorted(languages)


def build_string_unit(state, value):
    return {"stringUnit": {"state": state, "value": value.replace("\\n", "\n")}}


def build_plural_variation(category_values):
    """Build plural variation from a dict of {category: value}."""
    variation = {"plural": {}}
    for category in PLURAL_CATEGORIES:
        value = category_values.get(category)
        if value:
            variation["plural"][category] = build_string_unit("translated", value)
    return {"variations": variation}


def is_plural(row, languages):
    """Detect plural keys by checking if any language has non-empty _one or _other columns."""
    for lang in languages:
        if bool(row.get(f"{lang}_one", "").strip()) or bool(
            row.get(f"{lang}_other", "").strip()
        ):
            return True
    return False


def process_csv(csv_path):
    strings = {}

    with open(csv_path, "r", encoding="utf-8") as f:
        reader = csv.DictReader(f, delimiter=";")
        languages = detect_languages(reader.fieldnames)

        for row in reader:
            key = row.get("DEV_KEY", "").strip()
            if not key:
                continue

            entry = {"extractionState": "manual", "localizations": {}}

            if is_plural(row, languages):
                for lang in languages:
                    category_values = {}
                    for category in PLURAL_CATEGORIES:
                        val = row.get(f"{lang}_{category}", "").strip()
                        if val:
                            category_values[category] = val
                    if category_values:
                        entry["localizations"][lang] = build_plural_variation(
                            category_values
                        )
            else:
                for lang in languages:
                    value = row.get(lang, "").strip()
                    if value:
                        entry["localizations"][lang] = build_string_unit(
                            "translated", value
                        )

            strings[key] = entry

    return strings


def main():
    args = parse_args()

    csv_path = args.csv
    output_path = args.output

    if not os.path.exists(csv_path):
        print(f"Error: CSV file not found: {csv_path}", file=sys.stderr)
        sys.exit(1)

    strings = process_csv(csv_path)

    xcstrings = {
        "sourceLanguage": "en",
        "strings": strings,
        "version": "1.1",
    }
    content = to_xcode_json(xcstrings)

    # Leave the file alone when nothing changed, so a build never touches it (no diff, no
    # needless resource rebuild)
    if os.path.exists(output_path):
        with open(output_path, "r", encoding="utf-8") as f:
            if f.read() == content:
                print(f"{output_path} is up to date ({len(strings)} keys).")
                return

    with open(output_path, "w", encoding="utf-8") as f:
        f.write(content)

    print(f"Generated {output_path} with {len(strings)} keys.")


def sorted_like_xcode(value):
    """Every object's keys in Xcode's order: case-insensitive, as it saves a String Catalog."""
    if isinstance(value, dict):
        return {
            key: sorted_like_xcode(value[key])
            for key in sorted(value, key=lambda k: (k.lower(), k))
        }
    if isinstance(value, list):
        return [sorted_like_xcode(item) for item in value]
    return value


def to_xcode_json(value):
    """The catalog exactly as Xcode writes it: 2-space indent, `"key" : value`, raw UTF-8,
    no trailing newline. Opening and saving it in Xcode then changes nothing."""
    return json.dumps(sorted_like_xcode(value), ensure_ascii=False, indent=2, separators=(",", " : "))


if __name__ == "__main__":
    main()
