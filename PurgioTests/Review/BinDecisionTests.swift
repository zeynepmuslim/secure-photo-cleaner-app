//
//  BinDecisionTests.swift
//  PurgioTests
//

import Foundation
import Photos
import Testing
@testable import Purgio

@Suite("Bin decision progress")
struct BinDecisionTests {

    private func record(deleted: Int, kept: Int = 0, stored: Int = 0) -> ReviewCounts {
        ReviewCounts(currentIndex: 7, reviewed: deleted + kept + stored, deleted: deleted, kept: kept,
                     stored: stored, total: 20)
    }

    @Test(arguments: [UndoAction.ActionType.keep, .store])
    func movesOneItemInTheMonthRecord(type: UndoAction.ActionType) {
        let directory = TemporaryDirectory()
        let store = ReviewProgressStore(directory: directory.url)
        store.save(record(deleted: 3, kept: 2), forMonthKey: "2025-08")
        store.save(record(deleted: 5), forMonthKey: "year-2025")

        let key = BinDecision.moveProgress(monthKey: "2025-08", yearKey: "year-2025", mediaType: .image,
                                           to: type, in: store)

        #expect(key == "2025-08")
        let month = store.counts(forMonthKey: "2025-08")
        #expect(month.deleted == 2)
        #expect(month.kept == (type == .keep ? 3 : 2))
        #expect(month.stored == (type == .store ? 1 : 0))
        #expect(month.reviewed == 5)
        #expect(month.total == 20)
        #expect(month.currentIndex == 7)
        #expect(store.counts(forMonthKey: "year-2025").deleted == 5)
    }

    @Test func fallsBackToTheYearRecord() {
        let directory = TemporaryDirectory()
        let store = ReviewProgressStore(directory: directory.url)
        store.save(record(deleted: 4), forMonthKey: "year-2019", mediaType: .video)

        let key = BinDecision.moveProgress(monthKey: "2019-03", yearKey: "year-2019", mediaType: .video,
                                           to: .keep, in: store)

        #expect(key == "year-2019")
        let year = store.counts(forMonthKey: "year-2019", mediaType: .video)
        #expect(year.deleted == 3)
        #expect(year.kept == 1)
        #expect(store.getAllProgress()["video_2019-03"] == nil)
    }

    @Test func noRecordChangesNothing() {
        let directory = TemporaryDirectory()
        let store = ReviewProgressStore(directory: directory.url)
        store.save(record(deleted: 4), forMonthKey: "2019-03", mediaType: .video)

        let key = BinDecision.moveProgress(monthKey: "2019-03", yearKey: "year-2019", mediaType: .image,
                                           to: .store, in: store)

        #expect(key == nil)
        #expect(store.getAllProgress().count == 1)
        #expect(store.counts(forMonthKey: "2019-03", mediaType: .video).deleted == 4)
    }

    @Test func deletedNeverGoesBelowZero() {
        let directory = TemporaryDirectory()
        let store = ReviewProgressStore(directory: directory.url)
        store.save(record(deleted: 0, kept: 2), forMonthKey: "2025-08")
        BinDecision.moveProgress(monthKey: "2025-08", yearKey: "year-2025", mediaType: .image, to: .keep, in: store)
        #expect(store.counts(forMonthKey: "2025-08").deleted == 0)
        #expect(store.counts(forMonthKey: "2025-08").kept == 3)
    }
}
