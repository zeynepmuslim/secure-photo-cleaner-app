//
//  BinDecision.swift
//  Purgio
//
//  Created by ZeynepMüslim on 23.11.2026.
//

import Foundation
import Photos

/// Takes an item out of the Delete Bin as a review decision (Keep or Store) made from the bin's
/// preview: it leaves the bin, joins the kept or stored store (and album), the swipe's stats are
/// reversed, the month's progress moves one item from deleted to the new choice, and the undo
/// history's action for it changes type. Main thread only: the stores assert it.
enum BinDecision {

    static func apply(_ type: UndoAction.ActionType, to asset: PHAsset) {
        assert(Thread.isMainThread)
        guard type != .delete else { return }
        let id = asset.localIdentifier

        DeleteBinStore.shared.removeAssetId(id)
        switch type {
        case .keep:
            KeptAssetsStore.shared.addAssetId(id)
        case .store:
            WillBeStoredStore.shared.addAssetId(id)
            Task {
                _ = await PhotoLibraryService.shared.addAssetToWillBeStoredAlbum(asset: asset)
            }
        case .delete:
            break
        }

        // The swipe counted it as deleted; `StatsStore` is safe from any thread.
        let mediaType = asset.mediaType
        DispatchQueue.global(qos: .userInitiated).async {
            StatsStore.shared.undoDeletion(for: mediaType, bytes: asset.resourceMetadata().fileSize)
        }

        let date = asset.creationDate ?? Date()
        let monthKey = DateFormatterManager.shared.monthKey(from: date)
        let year = Calendar.current.component(.year, from: date)
        let yearKey = "year-\(year)"
        moveProgress(monthKey: monthKey, yearKey: yearKey, mediaType: mediaType, to: type)

        let mediaTypeKey = String(mediaType.rawValue)
        UndoHistoryManager.shared.changeActionType(
            assetLocalIdentifier: id,
            in: [
                SessionKey(monthKey: monthKey, mediaType: mediaTypeKey),
                SessionKey(monthKey: yearKey, mediaType: mediaTypeKey)
            ],
            to: type)
    }

    /// One item moves from deleted to kept or stored in its month's main record, or in its year's
    /// when the month has none (a sparse year is reviewed as one session, so its record is the
    /// year's). Reviewed and the total stay. Returns the key it changed, nil when neither has a record.
    @discardableResult
    static func moveProgress(monthKey: String, yearKey: String, mediaType: PHAssetMediaType,
                             to type: UndoAction.ActionType,
                             in store: ReviewProgressStore = .shared) -> String? {
        for key in [monthKey, yearKey] where moveProgress(key: key, mediaType: mediaType, to: type, in: store) {
            return key
        }
        return nil
    }

    private static func moveProgress(key: String, mediaType: PHAssetMediaType, to type: UndoAction.ActionType,
                                     in store: ReviewProgressStore) -> Bool {
        let recordKey = (mediaType == .video ? "video_" : "photo_") + key
        guard store.getAllProgress()[recordKey] != nil else { return false }
        var counts = store.counts(forMonthKey: key, mediaType: mediaType)
        counts.deleted = max(0, counts.deleted - 1)
        if type == .keep { counts.kept += 1 }
        if type == .store { counts.stored += 1 }
        store.save(counts, forMonthKey: key, mediaType: mediaType)
        return true
    }
}
