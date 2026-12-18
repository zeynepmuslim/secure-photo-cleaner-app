//
//  ScreenshotMode.swift
//  Purgio
//
//  Created by ZeynepMüslim on 18.12.2026.
//

#if DEBUG
import Foundation
import Photos
import UIKit

/// Throwaway seeding for App Store screenshots. Launch with `-uiTesting -screenshotMode`.
enum ScreenshotMode {

    static let argument = "-screenshotMode"
    static let heroMonthKey = "2026-11"

    static var isActive: Bool {
        ProcessInfo.processInfo.arguments.contains(argument)
    }

    /// `-screenshotRoute home|months|videos|hub|deck|similar`: where the app goes by itself after launch.
    static var route: String? {
        guard isActive, let i = ProcessInfo.processInfo.arguments.firstIndex(of: "-screenshotRoute"),
              i + 1 < ProcessInfo.processInfo.arguments.count else { return nil }
        return ProcessInfo.processInfo.arguments[i + 1]
    }

    /// Top-card pose for the deck shot, from `-screenshotSwipeOffset <x>` (0 = none).
    static var swipeOffset: CGFloat {
        guard isActive, let i = ProcessInfo.processInfo.arguments.firstIndex(of: "-screenshotSwipeOffset"),
              i + 1 < ProcessInfo.processInfo.arguments.count,
              let v = Double(ProcessInfo.processInfo.arguments[i + 1]) else { return 0 }
        return CGFloat(v)
    }

    static var poseDelay: Double {
        guard isActive, let i = ProcessInfo.processInfo.arguments.firstIndex(of: "-screenshotPoseDelay"),
              i + 1 < ProcessInfo.processInfo.arguments.count,
              let v = Double(ProcessInfo.processInfo.arguments[i + 1]) else { return 3 }
        return v
    }

    /// (reviewed share 0…1) per month; delete / keep / store split is fixed.
    private static let photoScenario: [String: Double] = [
        "2026-12": 0, "2026-11": -1, "2026-10": 1, "2026-09": 0.88, "2026-08": 0.3,
        "2026-07": 1, "2026-06": 0, "2026-05": 1, "2026-04": 0.22, "2026-03": 0,
        "2026-02": 1, "2026-01": 0.69,
    ]
    private static let videoScenario: [String: Double] = [
        "2026-12": 0, "2026-11": 0.4, "2026-10": 1, "2026-09": 0.6, "2026-08": 0.33,
        "2026-07": 1, "2026-06": 0, "2026-05": 1, "2026-04": 0.5, "2026-03": 0, "2026-02": 1, "2026-01": 0,
    ]

    /// Call in `didFinishLaunching`, after `UITestingLaunchMode.prepareIfNeeded()`, before stores load.
    static func prepareIfNeeded() {
        guard isActive else { return }
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard status == .authorized || status == .limited else {
            print("[ScreenshotMode] no photo access; grant it with simctl first")
            return
        }

        writeStats()
        writeStorageCache()

        var binIds: [String] = []
        var keptIds: [String] = []
        var storedIds: [String] = []
        var updates: [(monthKey: String, mediaType: PHAssetMediaType, currentIndex: Int, reviewedCount: Int,
                       deletedCount: Int, keptCount: Int, storedCount: Int, originalTotalCount: Int)] = []

        for (mediaType, scenario) in [(PHAssetMediaType.image, photoScenario), (.video, videoScenario)] {
            let byMonth = assetsByMonth(mediaType: mediaType)
            for (key, assets) in byMonth {
                let total = assets.count
                var reviewed: Int
                if mediaType == .image && key == heroMonthKey {
                    // The deck route swipes 5 itself (real undo history, bin "+3"); the rest show the result
                    reviewed = route == "deck" ? 62 : (route == "history" ? 57 : 67)
                } else {
                    reviewed = Int((Double(total) * (scenario[key] ?? 0)).rounded())
                }
                reviewed = min(reviewed, total)
                guard reviewed > 0 else { continue }
                var deleted = Int(Double(reviewed) * 0.41)
                var stored = reviewed >= 4 ? max(1, Int(Double(reviewed) * 0.12)) : 0
                if mediaType == .image && key == heroMonthKey {
                    deleted = reviewed == 62 ? 25 : (reviewed == 57 ? 24 : 28)
                    stored = reviewed == 57 ? 5 : 7
                }
                let kept = reviewed - deleted - stored
                // History: the record says 57 but only 52 are processed, so the 10 swipes land on assets 52…61
                // and the photo behind the sheet is asset 62 (both chosen by the user).
                let processedCount = (mediaType == .image && key == heroMonthKey && route == "history") ? 52 : reviewed
                var slice = assets.prefix(processedCount).map(\.localIdentifier)
                // The other 5 come from the month's end, out of sight, so the deck still counts 57 → 67.
                if processedCount < reviewed {
                    slice += assets.suffix(reviewed - processedCount).map(\.localIdentifier)
                }
                let isComplete = reviewed == total
                // Finished months: their deletions are gone already, so only open months fill the bin.
                if isComplete {
                    keptIds += slice
                } else {
                    binIds += slice.prefix(deleted)
                    storedIds += slice.dropFirst(deleted).prefix(stored)
                    keptIds += slice.dropFirst(deleted + stored)
                }
                updates.append((key, mediaType, reviewed, reviewed, deleted, kept, stored, total))
            }
        }

        // Hero month's filters: mixed states on the hub.
        let filters = MonthFilterStatusStore.shared
        filters.markFilterFinished(monthKey: heroMonthKey, filter: .screenshots)
        filters.markFilterFinished(monthKey: heroMonthKey, filter: .eyesClosed)
        filters.markFilterFinished(monthKey: heroMonthKey, filter: .timeLapse)
        let heroTotal = updates.first { $0.monthKey == heroMonthKey && $0.mediaType == .image }?.originalTotalCount ?? 0
        updates.append(("\(heroMonthKey)_largeFiles", .image, 38, 38, 14, 20, 4, heroTotal))
        // Video hub: unlike the photo hub, most of its filters are under way.
        updates.append(("\(heroMonthKey)_slowMotion", .video, 4, 4, 1, 2, 1, 6))
        updates.append(("\(heroMonthKey)_screenRecordings", .video, 3, 3, 2, 1, 0, 4))

        DeleteBinStore.shared.saveAssetIds(binIds)
        KeptAssetsStore.shared.addAssetIds(keptIds)
        WillBeStoredStore.shared.addAssetIds(storedIds)
        ReviewProgressStore.shared.batchSave(updates)
        print("[ScreenshotMode] seeded bin \(binIds.count), kept \(keptIds.count), stored \(storedIds.count)")
    }

    /// Swipes the deck/history routes make by themselves, oldest first.
    static var autoSwipes: [String] {
        switch route {
        case "deck": return ["l", "r", "l", "r", "l"]
        // The last five (newest, visible in the sheet) hit the user's picks: keep3, store, keep2, delete, keep
        case "history": return ["l", "l", "l", "r", "u", "r", "u", "r", "l", "r"]
        default: return []
        }
    }

    /// Called once the tab bar is on screen.
    static func runRoute(in tabBar: UITabBarController) {
        guard let route else { return }
        let key = heroMonthKey
        let title = DateFormatterManager.shared.displayMonth(fromMonthKey: key)
        let photosNav = tabBar.viewControllers?[1] as? UINavigationController
        switch route {
        case "months":
            tabBar.selectedIndex = 1
            (photosNav?.viewControllers.first as? MonthsListViewController)?.selectDetail(key: key)
        case "videos":
            tabBar.selectedIndex = 2
            let nav = tabBar.viewControllers?[2] as? UINavigationController
            (nav?.viewControllers.first as? MonthsListViewController)?.selectDetail(key: key)
        case "hub":
            MonthsListViewController.openHub(in: tabBar, mediaType: .image, title: title, key: key)
        case "videohub":
            tabBar.selectedIndex = 2
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                MonthsListViewController.openHub(in: tabBar, mediaType: .video, title: title, key: key)
            }
        case "deck", "similar", "history":
            MonthsListViewController.openHub(in: tabBar, mediaType: .image, title: title, key: key)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                let next: UIViewController = route != "similar"
                    ? MonthFilterStatusStore.FilterType.allContent.makeViewController(
                        monthTitle: title, monthKey: key, mediaType: .image)
                    : SimilarPhotosViewController.makeScan(monthTitle: title, monthKey: key)
                photosNav?.pushViewController(next, animated: false)
            }
        default:
            break
        }
    }

    /// A direct, synchronous fetch: this runs before the stores load, and `PhotoLibraryService`'s fetches are async.
    private static func assetsByMonth(mediaType: PHAssetMediaType) -> [String: [PHAsset]] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: true)]
        let result = PHAsset.fetchAssets(with: mediaType, options: options)
        var map: [String: [PHAsset]] = [:]
        result.enumerateObjects { asset, _, _ in
            guard let date = asset.creationDate else { return }
            map[DateFormatterManager.shared.monthKey(from: date), default: []].append(asset)
        }
        return map
    }

    /// Written by hand, before `StatsStore` loads it: the keys mirror its private `StatsData`.
    private static func writeStats() {
        let json: [String: Any] = [
            "photosReviewed": 1184, "photosDeleted": 437,
            "videosReviewed": 96, "videosDeleted": 41,
            "spaceSavedBytes": Int64(route == "deck" ? 18_400_000_000 : 18_410_000_000),
        ]
        try? FileManager.default.createDirectory(at: StoragePaths.purgio, withIntermediateDirectories: true)
        if let data = try? JSONSerialization.data(withJSONObject: json) {
            try? data.write(to: StoragePaths.purgio.appendingPathComponent("stats.json"))
        }
    }

    /// Written by hand so `StorageAnalysisManager` isn't started during launch; it reads this file at init.
    private static func writeStorageCache() {
        let gb: Int64 = 1_000_000_000
        let data = StorageAnalysisData(
            photosCount: 1442, photosBytes: 61_800_000_000,
            videosCount: 145, videosBytes: 38_300_000_000,
            totalDeviceBytes: 256 * gb, availableBytes: 81_600_000_000,
            lastAnalysisDate: Date().addingTimeInterval(1800))  // stays "Just now" through a capture session
        if let encoded = try? JSONEncoder().encode(data) {
            try? encoded.write(to: StoragePaths.purgio.appendingPathComponent("storageAnalysisCache.json"))
        }
    }
}
#endif
