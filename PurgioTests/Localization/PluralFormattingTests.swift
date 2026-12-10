//
//  PluralFormattingTests.swift
//  PurgioTests
//
//  Created by ZeynepMüslim on 10.12.2026.
//
//  Count strings are plural variations whose count is the first argument, followed by other arguments. These format
//  them through each language's compiled strings in the app bundle, so a variation that picks the wrong argument, or
//  a count sent through String(format:), shows up as "1 items".
//

import Foundation
import Testing
@testable import Purgio

@Suite("Plural formatting")
struct PluralFormattingTests {

    private static func format(_ key: String, language: String, _ arguments: CVarArg...) throws -> String {
        let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"), "No \(language).lproj")
        let bundle = try #require(Bundle(path: path))
        let format = bundle.localizedString(forKey: key, value: nil, table: nil)
        return String(format: format, locale: Locale(identifier: language), arguments: arguments)
    }

    @Test(arguments: [
        ("en", "1 item (", "3 items ("),
        ("es", "1 elemento (", "3 elementos ("),
    ])
    func countFirstWithMoreArguments(language: String, one: String, other: String) throws {
        let single = try Self.format("storageAnalysis.iCloudBannerText", language: language, 1, "2 MB", 5)
        let several = try Self.format("storageAnalysis.iCloudBannerText", language: language, 3, "2 MB", 5)
        #expect(single.replacingOccurrences(of: "\u{a0}", with: " ").contains(one), "\(single)")
        #expect(several.replacingOccurrences(of: "\u{a0}", with: " ").contains(other), "\(several)")
        #expect(several.contains("2 MB"), "\(several)")
    }

    @Test(arguments: ["analytics.itemsCleaned", "analytics.reviewedAndFreed", "dashboard.cleanedUpFallback"])
    func englishSingularHasNoPluralNoun(key: String) throws {
        let single = try Self.format(key, language: "en", 1, "4 MB")
        #expect(!single.contains("items"), "\(single)")
        #expect(single.contains("4 MB"), "\(single)")
    }
}
