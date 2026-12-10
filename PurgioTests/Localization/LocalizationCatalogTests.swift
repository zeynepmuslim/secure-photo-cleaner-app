//
//  LocalizationCatalogTests.swift
//  PurgioTests
//
//  Localizable.xcstrings is the source of every string, and Purgio/Resources/InfoPlist.xcstrings of the permission
//  prompts (edited in Xcode, or filled in by the Xcode agent). These tests read them (and the app's sources) from the
//  repo and fail, listing every bad key at once, on a key that isn't a dotted route, a language left incomplete, format
//  specifiers that differ from English, or a literal NSLocalizedString key with no entry.
//

import Foundation
import Testing

@Suite("Localization catalog")
struct LocalizationCatalogTests {

    // MARK: - Tests on the real catalog

    @Test func catalogHasStringsInSeveralLanguages() throws {
        let catalog = try Self.catalog()
        #expect(catalog.sourceLanguage == "en")
        #expect(!catalog.entries.isEmpty, "Localizable.xcstrings has no strings")
        #expect(catalog.languages.isSuperset(of: ["en", "tr"]), "Languages: \(catalog.languages.sorted())")
    }

    @Test func keysAreDottedRoutes() throws {
        let failures = try Self.catalog().entries
            .filter { !Self.isDottedRoute($0.key) }
            .map { "\"\($0.key)\"" }
        #expect(failures.isEmpty, Self.report("Keys that aren't <screen>.<camelCaseKey>", failures))
    }

    @Test func everyEntryIsCompletelyTranslated() throws {
        let catalog = try Self.catalog()
        let failures = catalog.entries.flatMap { entry in
            entry.completenessProblems(languages: catalog.languages).map { "\(entry.key): \($0)" }
        }
        #expect(failures.isEmpty, Self.report("Incomplete translations", failures))
    }

    @Test func formatSpecifiersMatch() throws {
        let catalog = try Self.catalog()
        let failures = catalog.entries.flatMap { entry in
            entry.specifierMismatches(reference: catalog.sourceLanguage).map { "\(entry.key): \($0)" }
        }
        #expect(failures.isEmpty, Self.report("Format specifiers that differ from English", failures))
    }

    @Test func infoPlistCatalogIsCompletelyTranslated() throws {
        let strings = try Self.catalog()
        let infoPlist = try Self.catalog("Purgio/Resources/InfoPlist.xcstrings")
        let keys = Set(infoPlist.entries.map(\.key))
        #expect(keys.isSuperset(of: ["NSPhotoLibraryUsageDescription", "NSPhotoLibraryAddUsageDescription"]),
                "InfoPlist.xcstrings keys: \(keys.sorted())")
        // The permission prompts come in every language the app's strings do.
        let languages = strings.languages.union(infoPlist.languages)
        let failures = infoPlist.entries.flatMap { entry in
            entry.completenessProblems(languages: languages).map { "\(entry.key): \($0)" }
        }
        #expect(failures.isEmpty, Self.report("Incomplete InfoPlist.xcstrings translations", failures))
    }

    @Test func everyLiteralKeyInCodeExists() throws {
        let keys = Set(try Self.catalog().entries.map(\.key))
        let allowlist = try Self.scriptAllowlist()
        let uses = try Self.literalKeyUses()
        #expect(!uses.isEmpty, "Found no NSLocalizedString calls under \(Self.sourceFolders)")
        let failures = uses
            .filter { !keys.contains($0.key) && !allowlist.contains($0.key) }
            .map { "\($0.key) (\($0.location))" }
        #expect(failures.isEmpty, Self.report("Keys used in code but missing from Localizable.xcstrings", failures))
    }

    // MARK: - Tests of the checks themselves

    @Test(arguments: [
        ("%@ and %d", "%d ve %@", false),               // order differs but types don't line up by position
        ("%1$@ of %2$d", "%2$d içinde %1$@", true),    // positional reorder
        ("%@ of %d", "%2$d içinde %1$@", true),        // implicit order vs explicit positions
        ("%d%%", "%%%d", true),                        // percent sign escapes ignored
        ("%d items", "%@ öğe", false),                 // type differs
        ("%lld items", "%d öğe", false),               // length modifier differs
        ("%@ saved", "kazanıldı", false),              // count differs
        ("Plain", "Düz", true),
    ])
    func specifierComparison(en: String, tr: String, matches: Bool) {
        #expect((FormatSignature(en) == FormatSignature(tr)) == matches)
    }

    @Test func completenessRules() {
        let languages: Set<String> = ["en", "tr"]
        let done = CatalogUnit(value: "x", state: "translated")
        func entry(_ localizations: [String: CatalogLocalization]) -> CatalogEntry {
            CatalogEntry(key: "x.y", localizations: localizations)
        }
        #expect(entry(["en": .init(unit: done), "tr": .init(unit: done)])
            .completenessProblems(languages: languages).isEmpty)
        #expect(entry(["en": .init(plural: ["one": done, "other": done]), "tr": .init(plural: ["one": done, "other": done])])
            .completenessProblems(languages: languages).isEmpty)
        // The Xcode agent's translations ("machine_translated") count as done.
        #expect(entry(["en": .init(unit: done), "tr": .init(unit: CatalogUnit(value: "x", state: "machine_translated"))])
            .completenessProblems(languages: languages).isEmpty)
        // A language missing, a unit not translated or empty, a "needs_review" unit, a plural without "other", both shapes at once.
        #expect(!entry(["en": .init(unit: done)]).completenessProblems(languages: languages).isEmpty)
        #expect(!entry(["en": .init(unit: done), "tr": .init(unit: CatalogUnit(value: "x", state: "new"))])
            .completenessProblems(languages: languages).isEmpty)
        #expect(!entry(["en": .init(unit: done), "tr": .init(unit: CatalogUnit(value: "x", state: "needs_review"))])
            .completenessProblems(languages: languages).isEmpty)
        #expect(!entry(["en": .init(unit: done), "tr": .init(unit: CatalogUnit(value: "", state: "translated"))])
            .completenessProblems(languages: languages).isEmpty)
        #expect(!entry(["en": .init(plural: ["one": done]), "tr": .init(plural: ["one": done, "other": done])])
            .completenessProblems(languages: languages).isEmpty)
        #expect(!entry(["en": .init(unit: done, plural: ["one": done, "other": done]), "tr": .init(unit: done)])
            .completenessProblems(languages: languages).isEmpty)
        #expect(!entry(["en": .init(), "tr": .init(unit: done)]).completenessProblems(languages: languages).isEmpty)
    }

    @Test func pluralSpecifiersAreComparedToEnglishOther() {
        func unit(_ value: String) -> CatalogUnit { CatalogUnit(value: value, state: "translated") }
        let english = CatalogLocalization(plural: ["one": unit("%lld item"), "other": unit("%lld items")])
        let good = CatalogEntry(key: "x.y", localizations: [
            "en": english, "tr": .init(plural: ["one": unit("%lld öğe"), "other": unit("%lld öğe")]),
        ])
        let bad = CatalogEntry(key: "x.y", localizations: [
            "en": english, "tr": .init(plural: ["one": unit("%d öğe"), "other": unit("%lld öğe")]),
        ])
        // "one" and "zero" may leave the number out; "other" may not.
        let spelledOut = CatalogEntry(key: "x.y", localizations: [
            "en": english, "es": .init(plural: ["one": unit("el elemento"), "zero": unit("ningún elemento"),
                                                "other": unit("%lld elementos")]),
        ])
        let otherWithoutCount = CatalogEntry(key: "x.y", localizations: [
            "en": english, "es": .init(plural: ["one": unit("%lld elemento"), "other": unit("los elementos")]),
        ])
        #expect(good.specifierMismatches(reference: "en").isEmpty)
        #expect(bad.specifierMismatches(reference: "en").count == 1)
        #expect(spelledOut.specifierMismatches(reference: "en").isEmpty)
        #expect(otherWithoutCount.specifierMismatches(reference: "en").count == 1)
    }

    @Test func dottedRoutes() {
        #expect(Self.isDottedRoute("deleteBin.binCountTitle"))
        #expect(Self.isDottedRoute("notification.title.binHasItems"))
        #expect(Self.isDottedRoute("notification.fallback1"))
        #expect(!Self.isDottedRoute("Delete All"))
        #expect(!Self.isDottedRoute("deleteBin"))
        #expect(!Self.isDottedRoute("deleteBin."))
        #expect(!Self.isDottedRoute("delete_bin.title"))
    }
}

// MARK: - Repo files

private extension LocalizationCatalogTests {

    static let sourceFolders = ["Purgio", "StorageAnalysisWidget"]

    /// PurgioTests/Localization/LocalizationCatalogTests.swift → the repo root.
    static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()

    static func read(_ relativePath: String) throws -> String {
        try String(contentsOf: repoRoot.appendingPathComponent(relativePath), encoding: .utf8)
    }

    static func catalog(_ relativePath: String = "Localizable.xcstrings") throws -> Catalog {
        let data = try Data(contentsOf: repoRoot.appendingPathComponent(relativePath))
        return try Catalog(data: data)
    }

    /// The ALLOWLIST of Scripts/localization-check.sh, so the build phase and this test share one list.
    static func scriptAllowlist() throws -> Set<String> {
        let script = try read("Scripts/localization-check.sh")
        guard let start = script.range(of: "ALLOWLIST=("),
              let end = script.range(of: ")", range: start.upperBound..<script.endIndex) else { return [] }
        let body = script[start.upperBound..<end.lowerBound]
        return Set(body.split(separator: "\n").compactMap { line in
            let entry = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false)[0]
                .trimmingCharacters(in: .whitespaces)
            return entry.isEmpty ? nil : entry
        })
    }

    /// Every literal `NSLocalizedString("…"` key in the app and widget sources, calls over several lines included.
    /// Interpolated keys can't be checked statically and are skipped, as in the script.
    static func literalKeyUses() throws -> [(key: String, location: String)] {
        let regex = try NSRegularExpression(pattern: #"NSLocalizedString\(\s*"((?:[^"\\]|\\.)*)""#)
        var uses: [(String, String)] = []
        for folder in sourceFolders {
            let folderURL = repoRoot.appendingPathComponent(folder)
            guard let enumerator = FileManager.default.enumerator(at: folderURL, includingPropertiesForKeys: nil) else {
                continue
            }
            for case let url as URL in enumerator where url.pathExtension == "swift" {
                let source = try String(contentsOf: url, encoding: .utf8)
                let ns = source as NSString
                for match in regex.matches(in: source, range: NSRange(location: 0, length: ns.length)) {
                    let key = ns.substring(with: match.range(at: 1))
                    if key.contains("\\(") { continue }
                    let line = ns.substring(to: match.range.location).filter { $0 == "\n" }.count + 1
                    let relative = url.path.replacingOccurrences(of: repoRoot.path + "/", with: "")
                    uses.append((key, "\(relative):\(line)"))
                }
            }
        }
        return uses
    }

    static func isDottedRoute(_ key: String) -> Bool {
        key.range(of: #"^[a-zA-Z]+(\.[a-zA-Z0-9]+)+$"#, options: .regularExpression) != nil
    }

    static func report(_ title: String, _ failures: [String]) -> Comment {
        Comment(rawValue: "\(title) (\(failures.count)):\n" + failures.map { "  • \($0)" }.joined(separator: "\n"))
    }
}

// MARK: - Catalog model

/// What the tests need of the String Catalog JSON: per key and language, a plain unit and / or plural units.
private struct Catalog {
    let sourceLanguage: String
    let entries: [CatalogEntry]

    /// The source language plus every language any entry holds: a language is translated completely or not at all.
    var languages: Set<String> {
        entries.reduce(into: [sourceLanguage]) { $0.formUnion($1.localizations.keys) }
    }

    init(data: Data) throws {
        let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        sourceLanguage = root["sourceLanguage"] as? String ?? "en"
        let strings = root["strings"] as? [String: [String: Any]] ?? [:]
        entries = strings.keys.sorted().map { key in
            let localizations = strings[key]?["localizations"] as? [String: [String: Any]] ?? [:]
            return CatalogEntry(key: key, localizations: localizations.mapValues(CatalogLocalization.init(json:)))
        }
    }
}

private struct CatalogUnit {
    let value: String
    let state: String
}

private struct CatalogLocalization {
    var unit: CatalogUnit?
    /// Plural category (`one`, `other`, …) → unit.
    var plural: [String: CatalogUnit] = [:]

    init(unit: CatalogUnit? = nil, plural: [String: CatalogUnit] = [:]) {
        self.unit = unit
        self.plural = plural
    }

    init(json: [String: Any]) {
        func unit(_ object: Any?) -> CatalogUnit? {
            guard let stringUnit = (object as? [String: Any])?["stringUnit"] as? [String: Any] else { return nil }
            return CatalogUnit(value: stringUnit["value"] as? String ?? "", state: stringUnit["state"] as? String ?? "")
        }
        self.unit = unit(json)
        let cases = (json["variations"] as? [String: Any])?["plural"] as? [String: Any] ?? [:]
        self.plural = cases.compactMapValues(unit)
    }

    /// Every unit with a label for messages: "" for the plain one, " (plural one)" for a plural case.
    var labeledUnits: [(label: String, unit: CatalogUnit)] {
        (unit.map { [("", $0)] } ?? []) + plural.keys.sorted().compactMap { category in
            plural[category].map { (" (plural \(category))", $0) }
        }
    }
}

private struct CatalogEntry {
    /// Translated by hand, or by the Xcode agent (saved as machine translated until someone marks it reviewed).
    static let acceptedStates: Set<String> = ["translated", "machine_translated"]

    let key: String
    let localizations: [String: CatalogLocalization]

    /// Each language has exactly one shape (a plain unit, or plurals with at least `one` and `other`), and every unit
    /// is translated (by hand or by the Xcode agent: "translated" or "machine_translated") and non-empty.
    func completenessProblems(languages: Set<String>) -> [String] {
        languages.sorted().flatMap { language -> [String] in
            guard let localization = localizations[language] else { return ["no \(language) value"] }
            if localization.unit == nil, localization.plural.isEmpty { return ["no \(language) value"] }
            if localization.unit != nil, !localization.plural.isEmpty {
                return ["\(language) has both a plain value and plural forms"]
            }
            var problems: [String] = []
            if !localization.plural.isEmpty {
                let missing = ["one", "other"].filter { localization.plural[$0] == nil }
                if !missing.isEmpty { problems.append("\(language) plural misses \(missing.joined(separator: ", "))") }
            }
            for (label, unit) in localization.labeledUnits {
                if unit.value.isEmpty {
                    problems.append("\(language)\(label) is empty")
                } else if !Self.acceptedStates.contains(unit.state) {
                    problems.append("\(language)\(label) is \"\(unit.state)\", not translated")
                }
            }
            return problems
        }
    }

    /// Every unit is compared with the reference language's plain value, or its plural `other`.
    func specifierMismatches(reference language: String) -> [String] {
        guard let source = localizations[language],
              let reference = source.unit ?? source.plural["other"] else { return [] }
        let referenceLabel = source.unit == nil ? "\(language) (plural other)" : language
        let expected = FormatSignature(reference.value)
        return localizations.keys.sorted().flatMap { other -> [String] in
            (localizations[other]?.labeledUnits ?? []).compactMap { label, unit in
                let name = other + label
                guard name != referenceLabel, !unit.value.isEmpty else { return nil }
                let actual = FormatSignature(unit.value)
                // A plural case that names a single count ("one", "zero") may spell it out instead ("the item you
                // picked"); any specifier it does have must still match.
                let spellsOutCount = label.hasPrefix(" (plural ") && label != " (plural other)" && actual.arguments.isEmpty
                return actual == expected || spellsOutCount ? nil : "\(referenceLabel) has \(expected), \(name) has \(actual)"
            }
        }
    }
}

// MARK: - Format specifiers

/// A string's format arguments as position → type (`@`, `d`, `lld`, …). Unnumbered specifiers take positions in
/// order, so `%@ … %d` equals `%2$d … %1$@`. `%%` isn't an argument.
private struct FormatSignature: Equatable, CustomStringConvertible {
    private static let regex = try? NSRegularExpression(
        pattern: #"%(?:(\d+)\$)?[-+ 0#']*(?:\d+|\*)?(?:\.(?:\d+|\*))?(hh|h|ll|l|q|z|t|j|L)?([@dDiuUxXoOfFeEgGcCsSpaA%])"#)

    let arguments: [Int: String]

    init(_ string: String) {
        var arguments: [Int: String] = [:]
        var nextPosition = 1
        let ns = string as NSString
        let matches = Self.regex?.matches(in: string, range: NSRange(location: 0, length: ns.length)) ?? []
        for match in matches {
            let conversion = ns.substring(with: match.range(at: 3))
            if conversion == "%" { continue }
            let length = match.range(at: 2).location == NSNotFound ? "" : ns.substring(with: match.range(at: 2))
            let position: Int
            if match.range(at: 1).location != NSNotFound, let explicit = Int(ns.substring(with: match.range(at: 1))) {
                position = explicit
            } else {
                position = nextPosition
                nextPosition += 1
            }
            arguments[position] = length + conversion
        }
        self.arguments = arguments
    }

    var description: String {
        arguments.isEmpty
            ? "no specifiers"
            : arguments.keys.sorted().map { "%\($0)$\(arguments[$0] ?? "")" }.joined(separator: ", ")
    }
}
