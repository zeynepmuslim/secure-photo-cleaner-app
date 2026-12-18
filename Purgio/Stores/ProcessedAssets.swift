//
//  ProcessedAssets.swift
//  Purgio
//
//  Created by ZeynepMüslim on 18.12.2026.
//

import Photos

/// "Processed" as every deck sees it: the asset is in the bin, kept or will-be-stored store.
/// Main thread only, as those stores are.
enum ProcessedAssets {

    static func isProcessed(_ id: String) -> Bool {
        DeleteBinStore.shared.hasAssetId(id) || KeptAssetsStore.shared.hasAssetId(id)
            || WillBeStoredStore.shared.hasAssetId(id)
    }

    static func count(in ids: [String], isProcessed: (String) -> Bool = ProcessedAssets.isProcessed) -> Int {
        ids.reduce(0) { $0 + (isProcessed($1) ? 1 : 0) }
    }

    /// A complete session whose live items aren't all processed (an item was deleted and another
    /// added, so the total resync saw no change) opens again: the record drops to what's processed
    /// (`ReviewProgressMath.reopenedForUnprocessed`) and the session's finished flags are cleared.
    /// Returns the saved record, or nil when nothing changed. Run after the total resync.
    @discardableResult
    static func reopenIfReplaced(monthKey: String, mediaType: PHAssetMediaType, assetIds: [String],
                                 progressStore: ReviewProgressStore = .shared,
                                 statusStore: MonthFilterStatusStore = .shared,
                                 isProcessed: (String) -> Bool = ProcessedAssets.isProcessed) -> ReviewCounts? {
        let record = progressStore.counts(forMonthKey: monthKey, mediaType: mediaType)
        // Only a complete record is checked, so the per-id lookups stay rare
        guard record.total > 0, record.reviewed >= record.total else { return nil }
        guard let reopened = ReviewProgressMath.reopenedForUnprocessed(
            record, liveCount: assetIds.count, processedCount: count(in: assetIds, isProcessed: isProcessed)) else { return nil }
        progressStore.save(reopened, forMonthKey: monthKey, mediaType: mediaType)
        statusStore.clearAllFinishedFilters(monthKey: monthKey)
        AppLog.breadcrumb(.review, "reopened a complete session with new items")
        return reopened
    }
}
