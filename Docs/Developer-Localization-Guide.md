# Developer Localization Guide

All strings live in one String Catalog at the repo root:

```
Localizable.xcstrings
```

It's the source of truth. Edit it in Xcode's String Catalog editor, or ask the Xcode agent to add or translate strings: changes go straight into the catalog and nothing overwrites them on build.

---

## Reporting a Wrong Translation

No files needed: [open a translation issue](https://github.com/zeynepmuslim/secure-photo-cleaner-app/issues/new?template=translation.yml) with the language, the screen, the current text and what it should say. Email works too: zeynep.muslim@icloud.com.

## Fixing a Translation Yourself

1. Open `Localizable.xcstrings` in Xcode.
2. Find the key (filter by key or text) and edit the value in your language's column.
3. Build. The **Localization check** build phase confirms every language is still complete.
4. Open a pull request.

---

## Adding a String

1. Use it in code with a dotted-route key: `NSLocalizedString("<screen>.<camelCaseKey>", comment: "…")`.
2. Add the key to `Localizable.xcstrings` with a value in **every** language the catalog has (today `en`, `tr` and `es`), each marked translated (the Xcode agent saves its translations as machine translated, which is accepted too; mark them translated once someone has reviewed them). String extraction is off on purpose (keys are routes, so Xcode would add entries whose English text is the key), so new keys don't appear on their own: add them by hand or ask the Xcode agent to add and translate them.
3. Build: a key used in code but missing from the catalog, or left untranslated in any language, fails the build.

## Adding a New Language

1. **Project → Info → Localizations → "+"**, pick the language (this adds it to `knownRegions`).
2. Translate every entry in `Localizable.xcstrings` for it, in Xcode or by asking the Xcode agent to translate the catalog into that language. Plural entries need the language's plural categories (`one`, `other`, and `zero` / `two` / `few` / `many` where the language uses them).
3. Build and run the tests (`Scripts/test.sh`). A language is translated completely or not at all: as soon as one entry has it, every entry must.
4. Test in the simulator: **Edit Scheme → Options → App Language**.

---

## Rules

- Never rename an existing key.
- Keep the same format specifiers (`%@`, `%d`, `%lld`) as the English text.
- If the word order differs in your language, use positional specifiers (`%1$@`, `%2$d`):
  ```
  EN: "You reviewed all %1$d photos in %2$@."
  TR: "%2$@'da tüm %1$d fotoğrafı incelediniz."
  ```
  `%1$d` is the first argument (the number), `%2$@` the second (text), so the sentence order can change freely.
- Counts use plural variations (Xcode: right-click the value → **Vary by Plural**), never "1 photos".
- Every value is marked translated or machine translated; "Needs Review" or "New" fails the build.

## What Checks It

- **Build:** `Scripts/localization-check.sh` (the Localization check phase) fails on a key that isn't a dotted route, a key used in code but missing from the catalog, and any entry not fully translated.
- **Tests:** `PurgioTests/Localization/LocalizationCatalogTests.swift` also checks plural forms and that format specifiers match English.
