//
//  TranslationsCSVTests.swift
//  PurgioTests
//
//  Localization/translations.csv is the source of every string. These tests read it (and the app's sources) from the
//  repo and fail, listing every bad key at once, on a missing translation, a duplicate key, a key that isn't a dotted
//  route, en/tr format specifiers that don't match, or a literal NSLocalizedString key with no row.
//

import Foundation
import Testing

@Suite("Translations CSV")
struct TranslationsCSVTests {

    // MARK: - Tests on the real CSV

    @Test func headerAndRowShape() throws {
        let table = try Self.table()
        #expect(table.header == CSVRow.expectedHeader, "Unexpected header: \(table.header.joined(separator: ";"))")
        let failures = table.rows
            .filter { $0.fields.count != CSVRow.expectedHeader.count }
            .map { "line \($0.line) (\($0.fields.first ?? "")): \($0.fields.count) fields" }
        #expect(failures.isEmpty, Self.report("Rows without exactly 7 fields", failures))
    }

    @Test func noDuplicateKeys() throws {
        let rows = try Self.translationRows()
        let lines = Dictionary(grouping: rows, by: \.key).filter { $0.value.count > 1 }
        let failures = lines
            .map { key, rows in "\(key): lines \(rows.map { String($0.line) }.joined(separator: ", "))" }
            .sorted()
        #expect(failures.isEmpty, Self.report("Duplicate DEV_KEYs", failures))
    }

    @Test func keysAreDottedRoutes() throws {
        let failures = try Self.translationRows()
            .filter { !Self.isDottedRoute($0.key) }
            .map { "line \($0.line): \"\($0.key)\"" }
        #expect(failures.isEmpty, Self.report("Keys that aren't <screen>.<camelCaseKey>", failures))
    }

    @Test func everyRowIsCompletelyTranslated() throws {
        let failures = try Self.translationRows().compactMap { row in
            row.completenessProblem.map { "\(row.key) (line \(row.line)): \($0)" }
        }
        #expect(failures.isEmpty, Self.report("Incomplete translations", failures))
    }

    @Test func formatSpecifiersMatch() throws {
        let failures = try Self.translationRows().flatMap { row in
            row.specifierMismatches.map { "\(row.key) (line \(row.line)): \($0)" }
        }
        #expect(failures.isEmpty, Self.report("Format specifiers that differ between columns", failures))
    }

    @Test func everyLiteralKeyInCodeExists() throws {
        let csvKeys = Set(try Self.translationRows().map(\.key))
        let allowlist = try Self.scriptAllowlist()
        let uses = try Self.literalKeyUses()
        #expect(!uses.isEmpty, "Found no NSLocalizedString calls under \(Self.sourceFolders)")
        let failures = uses
            .filter { !csvKeys.contains($0.key) && !allowlist.contains($0.key) }
            .map { "\($0.key) (\($0.location))" }
        #expect(failures.isEmpty, Self.report("Keys used in code but missing from translations.csv", failures))
    }

    // MARK: - Tests of the checks themselves

    @Test(arguments: [
        ("a;b;c", ["a", "b", "c"]),
        ("a;\"b;c\";d", ["a", "b;c", "d"]),
        ("a;\"say \"\"hi\"\"\";", ["a", "say \"hi\"", ""]),
        (";;", ["", "", ""]),
    ])
    func parserSplitsQuotedFields(line: String, expected: [String]) {
        #expect(CSVParser.parse(line).first?.fields == expected)
    }

    @Test func parserKeepsLineNumbersAndSkipsBlankLines() {
        let rows = CSVParser.parse("h;x\n\na;\"1\n2\"\nb;3\n")
        #expect(rows.map(\.line) == [1, 3, 5])
        #expect(rows[1].fields == ["a", "1\n2"])
    }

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
        func row(_ values: [String]) -> TranslationRow { TranslationRow(fields: ["x.y"] + values, line: 2) }
        #expect(row(["A", "B", "", "", "", ""]).completenessProblem == nil)
        #expect(row(["", "", "1", "2", "3", "4"]).completenessProblem == nil)
        #expect(row(["A", "", "", "", "", ""]).completenessProblem != nil)
        #expect(row(["", "", "1", "2", "3", ""]).completenessProblem != nil)
        #expect(row(["A", "B", "1", "2", "3", "4"]).completenessProblem != nil)
        #expect(row(["", "", "", "", "", ""]).completenessProblem != nil)
    }

    @Test func pluralSpecifiersAreComparedToEnglishOther() {
        let good = TranslationRow(fields: ["x.y", "", "", "%lld item", "%lld items", "%lld öğe", "%lld öğe"], line: 2)
        let bad = TranslationRow(fields: ["x.y", "", "", "%lld item", "%lld items", "%d öğe", "%lld öğe"], line: 2)
        #expect(good.specifierMismatches.isEmpty)
        #expect(bad.specifierMismatches.count == 1)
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

private extension TranslationsCSVTests {

    static let sourceFolders = ["Purgio", "StorageAnalysisWidget"]

    /// PurgioTests/Localization/TranslationsCSVTests.swift → the repo root.
    static let repoRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()

    static func read(_ relativePath: String) throws -> String {
        try String(contentsOf: repoRoot.appendingPathComponent(relativePath), encoding: .utf8)
    }

    static func table() throws -> (header: [String], rows: [CSVRow]) {
        let rows = CSVParser.parse(try read("Localization/translations.csv"))
        let header = try #require(rows.first, "translations.csv is empty").fields
        return (header, Array(rows.dropFirst()))
    }

    static func translationRows() throws -> [TranslationRow] {
        try table().rows.map { TranslationRow(fields: $0.fields, line: $0.line) }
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

// MARK: - CSV parsing

private struct CSVRow {
    static let expectedHeader = ["DEV_KEY", "en", "tr", "en_one", "en_other", "tr_one", "tr_other"]

    let fields: [String]
    /// 1-based line the row starts on.
    let line: Int
}

/// `;`-delimited, with Python `csv` quoting: a field in double quotes may hold `;` and newlines, `""` is a quote.
private enum CSVParser {
    static func parse(_ text: String) -> [CSVRow] {
        var rows: [CSVRow] = []
        var fields: [String] = []
        var field = ""
        var inQuotes = false
        var line = 1
        var rowStart = 1
        var chars = Array(text.replacingOccurrences(of: "\r\n", with: "\n"))
        chars.append("\n")

        var index = 0
        while index < chars.count {
            let char = chars[index]
            if inQuotes {
                if char == "\"" {
                    if index + 1 < chars.count, chars[index + 1] == "\"" {
                        field.append("\"")
                        index += 1
                    } else {
                        inQuotes = false
                    }
                } else {
                    if char == "\n" { line += 1 }
                    field.append(char)
                }
            } else {
                switch char {
                case "\"" where field.isEmpty:
                    inQuotes = true
                case ";":
                    fields.append(field)
                    field = ""
                case "\n":
                    fields.append(field)
                    if !(fields.count == 1 && fields[0].isEmpty) {
                        rows.append(CSVRow(fields: fields, line: rowStart))
                    }
                    fields = []
                    field = ""
                    line += 1
                    rowStart = line
                default:
                    field.append(char)
                }
            }
            index += 1
        }
        return rows
    }
}

// MARK: - Rows

private struct TranslationRow {
    let line: Int
    let key: String
    let en: String
    let tr: String
    let enOne: String
    let enOther: String
    let trOne: String
    let trOther: String

    init(fields: [String], line: Int) {
        func field(_ index: Int) -> String {
            index < fields.count ? fields[index].trimmingCharacters(in: .whitespaces) : ""
        }
        self.line = line
        key = field(0)
        en = field(1)
        tr = field(2)
        enOne = field(3)
        enOther = field(4)
        trOne = field(5)
        trOther = field(6)
    }

    private var pluralColumns: [(name: String, value: String)] {
        [("en_one", enOne), ("en_other", enOther), ("tr_one", trOne), ("tr_other", trOther)]
    }

    /// A row is plain (en + tr, no plural columns) or plural (all four plural columns, no en / tr).
    var completenessProblem: String? {
        let plainFilled = !en.isEmpty || !tr.isEmpty
        let pluralFilled = pluralColumns.contains { !$0.value.isEmpty }
        switch (plainFilled, pluralFilled) {
        case (false, false):
            return "every column is empty"
        case (true, true):
            return "fills both the plain and the plural columns"
        case (true, false):
            let missing = [("en", en), ("tr", tr)].filter { $0.1.isEmpty }.map(\.0)
            return missing.isEmpty ? nil : "missing \(missing.joined(separator: ", "))"
        case (false, true):
            let missing = pluralColumns.filter { $0.value.isEmpty }.map(\.name)
            return missing.isEmpty ? nil : "missing \(missing.joined(separator: ", "))"
        }
    }

    /// Plain rows compare tr with en; plural rows compare every form with en_other.
    var specifierMismatches: [String] {
        let pairs: [(reference: (String, String), other: (String, String))]
        if pluralColumns.contains(where: { !$0.value.isEmpty }) {
            pairs = [("en_one", enOne), ("tr_one", trOne), ("tr_other", trOther)].map { (("en_other", enOther), $0) }
        } else {
            pairs = [(("en", en), ("tr", tr))]
        }
        return pairs.compactMap { reference, other in
            let expected = FormatSignature(reference.1)
            let actual = FormatSignature(other.1)
            guard !other.1.isEmpty, expected != actual else { return nil }
            return "\(reference.0) has \(expected), \(other.0) has \(actual)"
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
