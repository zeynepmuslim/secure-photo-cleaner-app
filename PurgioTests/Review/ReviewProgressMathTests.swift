//
//  ReviewProgressMathTests.swift
//  PurgioTests
//

import Foundation
import Testing
@testable import Purgio

@Suite("Review progress math")
struct ReviewProgressMathTests {

    private func counts(index: Int = 0, reviewed: Int = 0, deleted: Int = 0, kept: Int = 0, stored: Int = 0,
                        total: Int = 0) -> ReviewCounts {
        ReviewCounts(currentIndex: index, reviewed: reviewed, deleted: deleted, kept: kept, stored: stored,
                     total: total)
    }

    // MARK: - Filter → main delta sync

    @Test func filterChangeIsAddedToTheMainRecord() throws {
        let main = try #require(ReviewProgressMath.mainRecordAfterFilterSave(
            filter: counts(index: 5, reviewed: 5, deleted: 3, kept: 1, stored: 1, total: 8),
            filterBefore: counts(index: 2, reviewed: 2, deleted: 1, kept: 1, total: 8),
            main: counts(index: 9, reviewed: 10, deleted: 4, kept: 5, stored: 1, total: 40)))
        #expect(main == counts(index: 9, reviewed: 13, deleted: 6, kept: 5, stored: 2, total: 40))
    }

    @Test func firstFilterSaveCountsFromZero() throws {
        let main = try #require(ReviewProgressMath.mainRecordAfterFilterSave(
            filter: counts(index: 3, reviewed: 3, deleted: 2, kept: 1, total: 6),
            filterBefore: .zero,
            main: counts(reviewed: 1, kept: 1, total: 20)))
        #expect(main.reviewed == 4)
        #expect(main.deleted == 2)
        #expect(main.kept == 2)
    }

    @Test func changedFilterTotalSkipsTheSync() {
        let main = ReviewProgressMath.mainRecordAfterFilterSave(
            filter: counts(reviewed: 4, deleted: 4, total: 9),
            filterBefore: counts(reviewed: 2, deleted: 2, total: 8),
            main: counts(reviewed: 10, deleted: 10, total: 40))
        #expect(main == nil)
    }

    @Test func noChangeSkipsTheSync() {
        let same = counts(index: 2, reviewed: 2, deleted: 1, kept: 1, total: 8)
        #expect(ReviewProgressMath.mainRecordAfterFilterSave(filter: same, filterBefore: same,
                                                             main: counts(total: 40)) == nil)
    }

    @Test func reviewedIsClampedToTheMainTotal() throws {
        let main = try #require(ReviewProgressMath.mainRecordAfterFilterSave(
            filter: counts(reviewed: 6, kept: 6, total: 6),
            filterBefore: .zero,
            main: counts(reviewed: 8, kept: 8, total: 10)))
        #expect(main.reviewed == 10)
        #expect(main.total == 10)
    }

    @Test func actionsAreScaledDownToReviewed() throws {
        let main = try #require(ReviewProgressMath.mainRecordAfterFilterSave(
            filter: counts(reviewed: 6, deleted: 6, total: 6),
            filterBefore: .zero,
            main: counts(reviewed: 8, deleted: 4, kept: 4, total: 10)))
        // 10 deleted + 4 kept = 14 actions over 10 reviewed: scaled by 10 / 14, rounded down.
        #expect(main.reviewed == 10)
        #expect(main.deleted == 7)
        #expect(main.kept == 2)
        #expect(main.deleted + main.kept + main.stored <= main.reviewed)
    }

    @Test func missingMainTotalFallsBackToTheFilters() throws {
        let main = try #require(ReviewProgressMath.mainRecordAfterFilterSave(
            filter: counts(reviewed: 3, stored: 3, total: 5),
            filterBefore: .zero,
            main: .zero))
        #expect(main.total == 5)
        #expect(main.reviewed == 3)
        #expect(main.stored == 3)
    }

    @Test func undoInTheFilterNeverDropsMainBelowZero() throws {
        let main = try #require(ReviewProgressMath.mainRecordAfterFilterSave(
            filter: counts(total: 5),
            filterBefore: counts(reviewed: 3, deleted: 3, total: 5),
            main: counts(reviewed: 1, deleted: 1, total: 20)))
        #expect(main.reviewed == 0)
        #expect(main.deleted == 0)
    }

    // MARK: - Resync

    @Test func matchingOrEmptyLiveCountChangesNothing() {
        let record = counts(reviewed: 4, deleted: 4, total: 10)
        #expect(ReviewProgressMath.resync(record, liveCount: 10) == .unchanged)
        #expect(ReviewProgressMath.resync(record, liveCount: 0) == .unchanged)
    }

    @Test func grownTotalKeepsCountersAndClearsFinishedFlags() {
        let record = counts(index: 4, reviewed: 10, deleted: 6, kept: 4, total: 10)
        var grown = record
        grown.total = 14
        #expect(ReviewProgressMath.resync(record, liveCount: 14) == .grew(grown, clearsFinishedFilters: true))
    }

    @Test func missingTotalIsFilledInWithoutClearingFlags() {
        let record = counts(reviewed: 3, kept: 3)
        var filled = record
        filled.total = 30
        #expect(ReviewProgressMath.resync(record, liveCount: 30) == .grew(filled, clearsFinishedFilters: false))
    }

    @Test func shrunkTotalClampsEveryCounterAndTheIndex() {
        let record = counts(index: 18, reviewed: 18, deleted: 8, kept: 6, stored: 4, total: 20)
        #expect(ReviewProgressMath.resync(record, liveCount: 12) ==
            .shrank(counts(index: 12, reviewed: 12, deleted: 8, kept: 4, stored: 0, total: 12)))
    }

    @Test func listResyncLeavesAMissingTotalAlone() {
        let record = ReviewCounts(currentIndex: 0, reviewed: 0, deleted: 0, kept: 0, stored: 0, total: 0)
        #expect(ReviewProgressMath.resyncKnownTotal(record, liveCount: 30) == .unchanged)
    }

    @Test func listResyncClampsAShrunkMonth() throws {
        // 38 of 40 reviewed, then 10 photos deleted outside the app.
        let record = ReviewCounts(currentIndex: 38, reviewed: 38, deleted: 20, kept: 15, stored: 3, total: 40)
        guard case .shrank(let clamped) = ReviewProgressMath.resyncKnownTotal(record, liveCount: 30) else {
            Issue.record("expected .shrank")
            return
        }
        #expect(clamped.total == 30)
        #expect(clamped.reviewed == 30)
        #expect(clamped.currentIndex <= 30)
        #expect(clamped.deleted + clamped.kept + clamped.stored <= clamped.reviewed)
        #expect(clamped.total - clamped.reviewed >= 0)
    }

    @Test func listResyncMatchesTheHubForAKnownTotal() {
        let record = ReviewCounts(currentIndex: 4, reviewed: 6, deleted: 2, kept: 3, stored: 1, total: 10)
        for live in [0, 6, 10, 14] {
            #expect(ReviewProgressMath.resyncKnownTotal(record, liveCount: live) ==
                    ReviewProgressMath.resync(record, liveCount: live))
        }
    }

    @Test(arguments: [0, 1, 5, 9])
    func clampedCountersNeverExceedReviewed(total: Int) {
        let record = counts(index: 9, reviewed: 9, deleted: 3, kept: 3, stored: 3, total: 9)
        let clamped = ReviewProgressMath.clamped(record, toTotal: total)
        #expect(clamped.reviewed == total)
        #expect(clamped.currentIndex == total)
        #expect(clamped.deleted + clamped.kept + clamped.stored <= clamped.reviewed)
    }

    // MARK: - Deck start

    @Test func firstUnprocessedSkipsProcessedItems() {
        let items = [("a", false), ("b", false), ("c", false)].map { (id: $0.0, isCloudOnly: $0.1) }
        let processed: Set = ["a", "b"]
        #expect(ReviewProgressMath.firstUnprocessedIndex(in: items, skipICloud: false) { processed.contains($0) } == 2)
    }

    @Test func cloudOnlyItemsAreSkippedOnlyWhenAsked() {
        let items = [("a", true), ("b", false)].map { (id: $0.0, isCloudOnly: $0.1) }
        #expect(ReviewProgressMath.firstUnprocessedIndex(in: items, skipICloud: true) { _ in false } == 1)
        #expect(ReviewProgressMath.firstUnprocessedIndex(in: items, skipICloud: false) { _ in false } == 0)
    }

    @Test func everythingDoneGivesTheCount() {
        let items = [("a", false), ("b", true)].map { (id: $0.0, isCloudOnly: $0.1) }
        #expect(ReviewProgressMath.firstUnprocessedIndex(in: items, skipICloud: true) { $0 == "a" } == 2)
        #expect(ReviewProgressMath.firstUnprocessedIndex(in: [], skipICloud: false) { _ in false } == 0)
    }

    // MARK: - Replaced items

    @Test func aCompleteRecordWithAnUnprocessedItemOpensAgain() throws {
        // The year's only video was deleted (1/1, 1 deleted) and a new one added: total unchanged
        let reopened = try #require(ReviewProgressMath.reopenedForUnprocessed(
            counts(index: 1, reviewed: 1, deleted: 1, total: 1), liveCount: 1, processedCount: 0))
        #expect(reopened == counts(index: 0, reviewed: 0, deleted: 0, total: 1))
    }

    @Test func reopeningClampsDeletedThenKeptThenStored() throws {
        let reopened = try #require(ReviewProgressMath.reopenedForUnprocessed(
            counts(index: 10, reviewed: 10, deleted: 4, kept: 4, stored: 2, total: 10),
            liveCount: 10, processedCount: 7))
        #expect(reopened == counts(index: 7, reviewed: 7, deleted: 4, kept: 3, stored: 0, total: 10))
    }

    @Test func aCompleteRecordWithEverythingProcessedStays() {
        #expect(ReviewProgressMath.reopenedForUnprocessed(
            counts(index: 3, reviewed: 3, kept: 3, total: 3), liveCount: 3, processedCount: 3) == nil)
    }

    @Test func onlyCompleteRecordsAreReopened() {
        #expect(ReviewProgressMath.reopenedForUnprocessed(
            counts(index: 1, reviewed: 1, kept: 1, total: 3), liveCount: 3, processedCount: 1) == nil)
        #expect(ReviewProgressMath.reopenedForUnprocessed(.zero, liveCount: 3, processedCount: 0) == nil)
    }

    // MARK: - Session bin increment

    @Test func sessionIncrementCountsOnlyThisSessionsIdsStillInTheBin() {
        let bin: Set<String> = ["earlier1", "earlier2", "a", "b"]
        // Earlier sessions' deletes of the month don't count; "c" was taken out of the bin
        #expect(ReviewProgressMath.sessionBinIncrement(sessionIds: ["a", "b", "c"]) { bin.contains($0) } == 2)
        #expect(ReviewProgressMath.sessionBinIncrement(sessionIds: []) { bin.contains($0) } == 0)
    }
}
