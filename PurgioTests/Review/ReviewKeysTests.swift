//
//  ReviewKeysTests.swift
//  PurgioTests
//
//  Month keys, year keys and the progress keys built from them.
//

import Foundation
import Photos
import Testing
@testable import Purgio

@Suite("Review keys")
struct ReviewKeysTests {

    private let formatter = DateFormatterManager.shared

    private func localDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) throws -> Date {
        try #require(Calendar.current.date(from: DateComponents(year: year, month: month, day: day,
                                                                hour: hour, minute: minute)))
    }

    @Test func monthKeyIsYearDashMonth() throws {
        #expect(formatter.monthKey(from: try localDate(2025, 8, 14)) == "2025-08")
        #expect(formatter.monthKey(from: try localDate(2026, 1, 1)) == "2026-01")
    }

    @Test func monthKeyFollowsTheLocalDayAtTheYearEdges() throws {
        #expect(formatter.monthKey(from: try localDate(2024, 12, 31, 23, 59)) == "2024-12")
        #expect(formatter.monthKey(from: try localDate(2025, 1, 1, 0, 0)) == "2025-01")
    }

    @Test func monthKeyUsesWesternDigitsAndTheGregorianYear() throws {
        let key = formatter.monthKey(from: try localDate(2025, 8, 14))
        #expect(key.allSatisfy { $0 == "-" || ("0"..."9").contains($0) })
    }

    @Test(arguments: ["2024-02", "2024-12", "2025-01", "1999-07"])
    func monthKeysRoundTrip(key: String) throws {
        let date = try #require(formatter.date(fromMonthKey: key))
        #expect(formatter.monthKey(from: date) == key)
    }

    @Test func monthRangeCoversTheWholeMonth() throws {
        let range = try #require(formatter.monthDateRange(forMonthKey: "2024-02"))
        #expect(range.start == (try localDate(2024, 2, 1, 0, 0)))
        #expect(range.end == (try localDate(2024, 3, 1, 0, 0)))
    }

    @Test func decemberRangeEndsInTheNextYear() throws {
        let range = try #require(formatter.monthDateRange(forMonthKey: "2024-12"))
        #expect(range.end == (try localDate(2025, 1, 1, 0, 0)))
    }

    @Test func yearKeysAreNotMonths() {
        #expect(formatter.date(fromMonthKey: "year-2019") == nil)
        #expect(formatter.monthName(fromMonthKey: "year-2019") == nil)
        #expect(formatter.monthDateRange(forMonthKey: "year-2019") == nil)
        #expect(formatter.monthName(fromMonthKey: "2019-03") != nil)
    }

    @Test func yearRangeCoversTheWholeYear() throws {
        let range = try #require(formatter.yearDateRange(forYearKey: "year-2019"))
        #expect(range.start == (try localDate(2019, 1, 1, 0, 0)))
        #expect(range.end == (try localDate(2020, 1, 1, 0, 0)))
        #expect(formatter.yearDateRange(forYearKey: "2019-03") == nil)
        #expect(formatter.yearDateRange(forYearKey: "year-abc") == nil)
    }

    @Test func progressKeysCarryTheMediaTypeAndFilterSubKey() {
        let directory = TemporaryDirectory()
        let store = ReviewProgressStore(directory: directory.url)
        let filter = MonthFilterStatusStore.FilterType.similar
        store.save(.zero, forMonthKey: "2025-08")
        store.save(.zero, forMonthKey: "2025-08", mediaType: .video)
        store.save(.zero, forMonthKey: "year-2019")
        store.save(.zero, forMonthKey: "2025-08_\(filter.rawValue)")
        #expect(Set(store.getAllProgress().keys) ==
            ["photo_2025-08", "video_2025-08", "photo_year-2019", "photo_2025-08_similar"])
    }

    @Test func sparseYearThresholdIsFifty() {
        #expect(GeneralConstants.BulkYear.sparseYearThreshold == 50)
    }
}
