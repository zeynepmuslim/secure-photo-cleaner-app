//
//  PreviewStores.swift
//  Purgio
//
//  Created by ZeynepMüslim on 08.12.2026.
//  Debug only (PreviewSupport is excluded from Release).
//

#if DEBUG
import Photos
import UIKit

/// Store instances seeded with sample data, for screens that take their stores as parameters. Built only through
/// the stores' test inits (`init(directory:)`, `init(defaults:)`), each in its own temporary directory and defaults
/// suite, so a preview never reads or writes the app's real `Documents/Purgio/` data.
/// The files live for the process; the system clears the temporary directory.
@MainActor
struct PreviewStores {

    enum Scenario {
        /// Nothing reviewed, saved or stored yet
        case fresh
        /// Some months reviewed: deletions with their bytes, kept and stored items, one month in progress, one done
        case active
    }

    /// The month in progress in `.active`
    static let monthInProgress = "2025-08"
    /// The finished month in `.active`
    static let monthDone = "2025-07"

    let settings: SettingsStore
    let stats: StatsStore
    let stored: WillBeStoredStore
    let progress: ReviewProgressStore

    init(_ scenario: Scenario) {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("PurgioPreview", isDirectory: true)
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        // Never fall back to `.standard`: a preview must not touch the app's real settings
        guard let defaults = UserDefaults(suiteName: "PurgioPreview.\(UUID().uuidString)") else {
            preconditionFailure("PreviewStores: couldn't create a defaults suite")
        }

        settings = SettingsStore(defaults: defaults)
        stats = StatsStore(directory: directory)
        stored = WillBeStoredStore(directory: directory)
        progress = ReviewProgressStore(directory: directory)

        if scenario == .active {
            seedActive()
        }
    }

    private func seedActive() {
        // 120 photos and 14 videos reviewed; 38 photos (4.2 MB each) and 5 videos (180 MB each) swiped to the bin
        for _ in 0..<120 { stats.recordReview(for: .image) }
        for _ in 0..<14 { stats.recordReview(for: .video) }
        for _ in 0..<38 { stats.recordDeletion(for: .image, bytes: 4_200_000) }
        for _ in 0..<5 { stats.recordDeletion(for: .video, bytes: 180_000_000) }

        stored.addAssetIds((1...9).map { "preview-stored-\($0)" })

        progress.saveProgress(
            forMonthKey: Self.monthInProgress, mediaType: .image,
            currentIndex: 21, reviewedCount: 21, deletedCount: 5, keptCount: 13, storedCount: 3,
            originalTotalCount: 29)
        progress.saveProgress(
            forMonthKey: Self.monthDone, mediaType: .image,
            currentIndex: 12, reviewedCount: 12, deletedCount: 4, keptCount: 8, storedCount: 0,
            originalTotalCount: 12)
    }
}
#endif
