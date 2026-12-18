//
//  FormattingTests.swift
//  PurgioTests
//
//  Counts, percents, byte sizes and the bin slot's width.
//

import Foundation
import Testing
import UIKit
@testable import Purgio

@Suite("Formatting")
struct FormattingTests {

    @Test(arguments: [
        (0, "0"), (999, "999"), (1_000, "1K"), (1_500, "1.5K"), (1_599, "1.5K"),
        (9_999, "9.9K"), (10_000, "10K"), (12_345, "12K"), (999_999, "999K"),
    ])
    func compactFormattedInEnglish(value: Int, expected: String) {
        #expect(value.compactFormatted(localization: "en", suffix: "K") == expected)
    }

    @Test(arguments: [(999, "999"), (1_000, "1B"), (1_500, "1,5B"), (9_950, "9,9B"), (12_345, "12B")])
    func compactFormattedInTurkish(value: Int, expected: String) {
        #expect(value.compactFormatted(localization: "tr", suffix: "B") == expected)
    }

    @Test(arguments: [
        (999, "999"), (9_999, "9999"), (10_000, "1万"), (25_000, "2.5万"), (25_999, "2.5万"),
        (99_999, "9.9万"), (100_000, "10万"), (123_456, "12万"),
    ])
    func compactFormattedInChineseCountsTenThousands(value: Int, expected: String) {
        #expect(value.compactFormatted(localization: "zh-Hans", suffix: "万") == expected)
    }

    @Test(arguments: [
        (done: 0, total: 10, percent: 0),
        (done: 5, total: 0, percent: 0),
        (done: 1, total: 1_000, percent: 1),
        (done: 1, total: 3, percent: 33),
        (done: 2, total: 3, percent: 67),
        (done: 999, total: 1_000, percent: 99),
        (done: 10, total: 10, percent: 100),
        (done: 12, total: 10, percent: 100),
    ])
    func roundedPercentStaysOneToNinetyNineWhileInProgress(done: Int, total: Int, percent: Int) {
        #expect(done.roundedPercent(of: total) == percent)
    }

    @Test func formattedBytesCountsInThousands() {
        // `.file` counts 1 MB as 1,000,000 bytes.
        let megabyte = Int64(1_000_000).formattedBytes(allowedUnits: [.useMB])
        #expect(megabyte.contains("1"))
        #expect(megabyte.contains("MB"))
        #expect(!megabyte.contains("0,95") && !megabyte.contains("0.95"))
        #expect(Int64(3_000_000_000).formattedBytes().contains("GB"))
    }

    @Test func formattedBytesKeepsTrailingZeros() {
        // 476.50 GB beside 494.38 GB: both keep two fraction digits.
        let padded = Int64(476_500_000_000).formattedBytes(allowedUnits: [.useGB])
        #expect(padded.contains("476,50") || padded.contains("476.50"))
    }

    @Test func formattedBytesWritesZeroAsANumber() {
        #expect(Int64(0).formattedBytes().first?.isNumber == true)
    }

    @Test func savedSizesUseTheSharedByteFormat() {
        // Analytics and the impact card once printed "3.17 GB" by hand, ignoring the language's decimal separator.
        let bytes: Int64 = 3_400_000_000
        let data = DashboardCardManager.AnalyticsData(
            photosReviewed: 0, photosDeleted: 0, videosReviewed: 0, videosDeleted: 0, totalSavedBytes: bytes)
        #expect(data.formattedTotalSaved == bytes.formattedBytes())

        let directory = TemporaryDirectory()
        let stats = StatsStore(directory: directory.url)
        stats.recordDeletion(for: .image, bytes: bytes)
        #expect(stats.formattedSpaceSaved() == bytes.formattedBytes())
    }

    @MainActor
    @Test func binSlotIsAtLeastTheCompactWidth() {
        #expect(FloatingBinButton.slotWidth(forCount: 0) >= GeneralConstants.BinSlot.compactWidth)
        #expect(FloatingBinButton.slotWidth(forCount: 7) >= 96)
    }

    @MainActor
    @Test func binSlotCapsAtNinetyNinePlus() {
        let capped = FloatingBinButton.slotWidth(forCount: 100)
        #expect(FloatingBinButton.slotWidth(forCount: 5_000) == capped)
        #expect(FloatingBinButton.slotWidth(forCount: 99) <= capped)
        #expect(FloatingBinButton.slotWidth(forCount: 7) <= FloatingBinButton.slotWidth(forCount: 99))
    }
}
