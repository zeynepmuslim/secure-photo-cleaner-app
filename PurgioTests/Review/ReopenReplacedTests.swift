//
//  ReopenReplacedTests.swift
//  PurgioTests
//

import Foundation
import Photos
import Testing
@testable import Purgio

@MainActor
@Suite("Reopen a complete session with a replaced item")
struct ReopenReplacedTests {

    @Test func aReplacedItemReopensTheRecordAndClearsTheFlags() throws {
        let directory = TemporaryDirectory()
        let progress = ReviewProgressStore(directory: directory.url)
        let status = MonthFilterStatusStore(directory: directory.url)
        progress.save(ReviewCounts(currentIndex: 1, reviewed: 1, deleted: 1, kept: 0, stored: 0, total: 1),
                      forMonthKey: "year-2025", mediaType: .video)
        status.markFilterFinished(monthKey: "year-2025", filter: .allContent)

        let reopened = try #require(ProcessedAssets.reopenIfReplaced(
            monthKey: "year-2025", mediaType: .video, assetIds: ["new"],
            progressStore: progress, statusStore: status, isProcessed: { _ in false }))

        #expect(reopened.reviewed == 0)
        #expect(progress.counts(forMonthKey: "year-2025", mediaType: .video) == reopened)
        #expect(!status.isFilterFinished(monthKey: "year-2025", filter: .allContent))
    }

    @Test func aSessionWithNothingNewStaysComplete() {
        let directory = TemporaryDirectory()
        let progress = ReviewProgressStore(directory: directory.url)
        let status = MonthFilterStatusStore(directory: directory.url)
        let record = ReviewCounts(currentIndex: 2, reviewed: 2, deleted: 0, kept: 2, stored: 0, total: 2)
        progress.save(record, forMonthKey: "2025-08", mediaType: .image)
        status.markFilterFinished(monthKey: "2025-08", filter: .allContent)

        #expect(ProcessedAssets.reopenIfReplaced(
            monthKey: "2025-08", mediaType: .image, assetIds: ["a", "b"],
            progressStore: progress, statusStore: status, isProcessed: { _ in true }) == nil)
        #expect(progress.counts(forMonthKey: "2025-08", mediaType: .image) == record)
        #expect(status.isFilterFinished(monthKey: "2025-08", filter: .allContent))
    }
}
