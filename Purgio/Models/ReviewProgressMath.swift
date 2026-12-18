//
//  ReviewProgressMath.swift
//  Purgio
//
//  Created by ZeynepMüslim on 24.11.2026.
//

import Foundation

/// One `ReviewProgressStore` record as plain values.
struct ReviewCounts: Equatable {
    var currentIndex: Int
    var reviewed: Int
    var deleted: Int
    var kept: Int
    var stored: Int
    var total: Int

    static let zero = ReviewCounts(currentIndex: 0, reviewed: 0, deleted: 0, kept: 0, stored: 0, total: 0)
}

/// The review model's arithmetic, kept free of stores and PhotoKit so it can be tested on its own.
enum ReviewProgressMath {

    // MARK: - Filter → main delta sync

    /// What a filter session's save writes to the month's main record, or nil when only the filter's
    /// own record is saved: the filter's total changed since its last save (the deltas would mean
    /// nothing), or nothing changed.
    ///
    /// The filter's change since its last save is added to the main record. Reviewed is clamped to the
    /// main total (the filter's total when the main record has none yet); delete + keep + store is
    /// scaled down so it never exceeds reviewed. The main record's `currentIndex` stays, and its total
    /// never shrinks.
    static func mainRecordAfterFilterSave(filter now: ReviewCounts, filterBefore before: ReviewCounts,
                                          main: ReviewCounts) -> ReviewCounts? {
        guard before.total == 0 || before.total == now.total else { return nil }

        let deltaReviewed = now.reviewed - before.reviewed
        let deltaDeleted = now.deleted - before.deleted
        let deltaKept = now.kept - before.kept
        let deltaStored = now.stored - before.stored
        guard deltaReviewed != 0 || deltaDeleted != 0 || deltaKept != 0 || deltaStored != 0 else { return nil }

        let mainTotal = main.total > 0 ? main.total : now.total

        let newReviewed = max(0, main.reviewed + deltaReviewed)
        let newDeleted = max(0, main.deleted + deltaDeleted)
        let newKept = max(0, main.kept + deltaKept)
        let newStored = max(0, main.stored + deltaStored)

        let clampedReviewed = mainTotal > 0 ? min(newReviewed, mainTotal) : newReviewed
        let actionSum = newDeleted + newKept + newStored
        let scale: Double =
            (actionSum > clampedReviewed && clampedReviewed > 0)
            ? Double(clampedReviewed) / Double(actionSum)
            : 1.0

        return ReviewCounts(
            currentIndex: main.currentIndex,
            reviewed: clampedReviewed,
            deleted: scale < 1.0 ? Int(Double(newDeleted) * scale) : newDeleted,
            kept: scale < 1.0 ? Int(Double(newKept) * scale) : newKept,
            stored: scale < 1.0 ? Int(Double(newStored) * scale) : newStored,
            total: max(mainTotal, main.total))
    }

    // MARK: - Total-count resync

    enum Resync: Equatable {
        /// The live count matches the record (or there's nothing live): nothing to save.
        case unchanged
        /// The total grew (or was missing): save it with the same counters. `clearsFinishedFilters`
        /// is true when a known total grew, so the month's finished filters open again.
        case grew(ReviewCounts, clearsFinishedFilters: Bool)
        /// The total shrank: reviewed, deleted, kept, stored and `currentIndex` are clamped to it.
        case shrank(ReviewCounts)
    }

    /// The month hub's resync of a stored record against the live item count.
    static func resync(_ record: ReviewCounts, liveCount: Int) -> Resync {
        guard liveCount > 0, liveCount != record.total else { return .unchanged }

        if record.total == 0 || liveCount > record.total {
            var grown = record
            grown.total = liveCount
            return .grew(grown, clearsFinishedFilters: record.total > 0)
        }

        return .shrank(clamped(record, toTotal: liveCount))
    }

    /// The months list's resync: like `resync`, but a record with no total yet stays as it is, so
    /// listing the months never writes a record for a month that was never opened.
    static func resyncKnownTotal(_ record: ReviewCounts, liveCount: Int) -> Resync {
        guard record.total > 0 else { return .unchanged }
        return resync(record, liveCount: liveCount)
    }

    /// `record` with a smaller total: reviewed is clamped to it, then deleted, kept and stored in
    /// that order to what's reviewed, and `currentIndex` to the total.
    static func clamped(_ record: ReviewCounts, toTotal total: Int) -> ReviewCounts {
        let total = max(0, total)
        let reviewed = min(record.reviewed, total)
        let deleted = min(record.deleted, reviewed)
        let kept = min(record.kept, max(0, reviewed - deleted))
        let stored = min(record.stored, max(0, reviewed - deleted - kept))
        return ReviewCounts(
            currentIndex: min(record.currentIndex, total),
            reviewed: reviewed, deleted: deleted, kept: kept, stored: stored,
            total: total)
    }

    // MARK: - Replaced items

    /// A complete record whose session now holds items that aren't processed (one was deleted and
    /// another added, so the total didn't change): reviewed drops to what's processed, deleted, kept
    /// and stored are clamped to it in that order, and `currentIndex` to it; the total stays. Nil when
    /// the record isn't complete or every live item is processed. Applied after the total resync.
    static func reopenedForUnprocessed(_ record: ReviewCounts, liveCount: Int, processedCount: Int) -> ReviewCounts? {
        guard record.total > 0, record.reviewed >= record.total else { return nil }
        let processed = max(0, processedCount)
        guard processed < liveCount else { return nil }
        let reviewed = min(record.reviewed, processed)
        let deleted = min(record.deleted, reviewed)
        let kept = min(record.kept, max(0, reviewed - deleted))
        let stored = min(record.stored, max(0, reviewed - deleted - kept))
        return ReviewCounts(
            currentIndex: min(record.currentIndex, processed),
            reviewed: reviewed, deleted: deleted, kept: kept, stored: stored,
            total: record.total)
    }

    // MARK: - Session bin increment

    /// The deck's "+N": how many of the ids this session put in the bin are still there.
    static func sessionBinIncrement(sessionIds: Set<String>, isInBin: (String) -> Bool) -> Int {
        sessionIds.reduce(0) { $0 + (isInBin($1) ? 1 : 0) }
    }

    // MARK: - Deck start

    /// Index of the first item still to review: not processed, and not an iCloud-only item being
    /// skipped. `items.count` when every item is done.
    static func firstUnprocessedIndex(in items: [(id: String, isCloudOnly: Bool)], skipICloud: Bool,
                                      isProcessed: (String) -> Bool) -> Int {
        items.firstIndex { item in
            !(isProcessed(item.id) || (skipICloud && item.isCloudOnly))
        } ?? items.count
    }
}
