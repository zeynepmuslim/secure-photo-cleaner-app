//
//  PreviewSamples.swift
//  Purgio
//
//  Created by ZeynepMüslim on 08.12.2026.
//  Debug only (PreviewSupport is excluded from Release).
//

#if DEBUG
import UIKit

/// Fixed sample values the catalog's groups share. Text comes from the app's own localization keys, so previews
/// read the same in English and Turkish.
enum PreviewSamples {

    // MARK: - Storage

    /// Analyzed an hour ago, so the "last analyzed" text doesn't change between runs.
    static let storageFresh = StorageAnalysisData(
        photosCount: 4312,
        photosBytes: 12_400_000_000,
        videosCount: 286,
        videosBytes: 31_800_000_000,
        totalDeviceBytes: 128_000_000_000,
        availableBytes: 36_000_000_000,
        lastAnalysisDate: Date().addingTimeInterval(-3600)
    )

    static let storageStale = StorageAnalysisData(
        photosCount: 4312,
        photosBytes: 12_400_000_000,
        videosCount: 286,
        videosBytes: 31_800_000_000,
        totalDeviceBytes: 128_000_000_000,
        availableBytes: 36_000_000_000,
        lastAnalysisDate: Date().addingTimeInterval(-10 * 24 * 3600)
    )

    /// iCloud Photos sync on: only the device's totals are known.
    static let storageICloud = StorageAnalysisData(
        photosCount: 0,
        photosBytes: 0,
        videosCount: 0,
        videosBytes: 0,
        totalDeviceBytes: 128_000_000_000,
        availableBytes: 36_000_000_000,
        lastAnalysisDate: Date().addingTimeInterval(-3600),
        iCloudPhotosSyncOn: true
    )

    static let storageScanning = StorageAnalysisState.loadingWithBasicInfo(
        totalBytes: 128_000_000_000,
        availableBytes: 36_000_000_000
    )

    static let storageError = StorageAnalysisState.error(NSError(domain: "preview", code: 0))

    // MARK: - Month progress

    static let overviewInProgress = ProgressOverviewState(
        reviewed: 21, total: 29, deleted: 5, kept: 13, stored: 3, isVideo: false)
    static let overviewNotStarted = ProgressOverviewState(
        reviewed: 0, total: 92, deleted: 0, kept: 0, stored: 0, isVideo: false)
    static let overviewDone = ProgressOverviewState(
        reviewed: 12, total: 12, deleted: 4, kept: 8, stored: 0, isVideo: true)
    static let overviewNoTotal = ProgressOverviewState(
        reviewed: 0, total: 0, deleted: 0, kept: 0, stored: 0, isVideo: false)

    // MARK: - Scan meter

    static let scanStarting = ScanMeterState(
        checked: nil,
        total: 57,
        findsTitle: Strings.legendFound,
        footnote: Strings.gettingReadyPhotos,
        footnoteAccessibility: Strings.gettingReadyPhotos
    )

    static let scanChecking = ScanMeterState(
        checked: 23,
        found: 3,
        total: 57,
        findsTitle: Strings.legendFound,
        footnote: Strings.timeLeftSeconds(8),
        footnoteAccessibility: Strings.timeLeftSecondsAccessibility(8)
    )

    static let scanDone = ScanMeterState(
        checked: 57,
        found: 6,
        total: 57,
        findsTitle: Strings.legendFound,
        footnote: Strings.openingPhoto,
        footnoteAccessibility: Strings.openingPhoto
    )

    // MARK: - Dashboard

    static let dashboardMotivation = DashboardCardContent.motivation(
        title: Strings.newMemories,
        subtitle: Strings.oldestFiles,
        action: .viewOldestYear(year: "2017")
    )

    static let dashboardAnalytics = DashboardCardContent.analytics(
        title: Strings.yourImpact,
        subtitle: Strings.itemsCleaned(count: 43, saved: Int64(1_060_000_000).formattedBytes())
    )

    static let dashboardResume = DashboardCardContent.motivation(
        title: Strings.continueWhereLeftOff,
        subtitle: Strings.continueMonth(DateFormatterManager.shared.displayMonth(fromMonthKey: "2024-10")),
        action: .resumeMonth(monthKey: "2024-10", mediaType: .image)
    )

    // MARK: - Hosts

    /// The view pinned inside a screen-colored host with `padding` on every side, as a card sits on its screen.
    @MainActor
    static func onBackground(
        _ view: UIView,
        padding: CGFloat = GeneralConstants.EdgePadding.medium,
        background: UIColor = .mainBackground
    ) -> UIView {
        let host = UIView()
        host.backgroundColor = background
        view.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(view)
        NSLayoutConstraint.activate([
            view.topAnchor.constraint(equalTo: host.topAnchor, constant: padding),
            view.bottomAnchor.constraint(equalTo: host.bottomAnchor, constant: -padding),
            view.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: padding),
            view.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -padding)
        ])
        return host
    }

    /// The view at its own height, full width less `padding`, vertically centered in a host (cards and rows that
    /// size their own height).
    @MainActor
    static func pinnedWidth(
        _ view: UIView,
        padding: CGFloat = GeneralConstants.EdgePadding.medium,
        background: UIColor = .mainBackground
    ) -> UIView {
        let host = UIView()
        host.backgroundColor = background
        view.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: padding),
            view.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -padding),
            view.centerYAnchor.constraint(equalTo: host.centerYAnchor)
        ])
        return host
    }

    /// The view at its own size, centered in a screen-colored host (views that size themselves).
    @MainActor
    static func centered(_ view: UIView, background: UIColor = .mainBackground) -> UIView {
        let host = UIView()
        host.backgroundColor = background
        view.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(view)
        NSLayoutConstraint.activate([
            view.centerXAnchor.constraint(equalTo: host.centerXAnchor),
            view.centerYAnchor.constraint(equalTo: host.centerYAnchor)
        ])
        return host
    }
}

extension UIImage {
    /// One of the seven bundled sample photos (`photo1_large`…`photo7_large`, the photo access sheet's art);
    /// `index` wraps around, so any number picks a photo.
    static func previewPhoto(_ index: Int) -> UIImage {
        let number = ((index - 1) % 7 + 7) % 7 + 1
        return UIImage(named: "photo\(number)_large") ?? UIImage()
    }
}
// MARK: - Strings

private enum Strings {
    static let legendFound = NSLocalizedString("processing.legendFound", comment: "")
    static let gettingReadyPhotos = NSLocalizedString("processing.gettingReadyPhotos", comment: "")
    static let openingPhoto = NSLocalizedString("processing.openingPhoto", comment: "")
    static let newMemories = NSLocalizedString("motivation.newMemories", comment: "")
    static let oldestFiles = NSLocalizedString("suggestion.oldestFiles", comment: "")
    static let yourImpact = NSLocalizedString("dashboard.yourImpact", comment: "")
    static let continueWhereLeftOff = NSLocalizedString("dashboard.continueWhereLeftOff", comment: "")

    static func itemsCleaned(count: Int, saved: String) -> String {
        String.localizedStringWithFormat(NSLocalizedString("analytics.itemsCleaned", comment: ""), count, saved)
    }

    static func continueMonth(_ month: String) -> String {
        String(format: NSLocalizedString("dashboard.continueMonth", comment: ""), month)
    }

    static func timeLeftSeconds(_ seconds: Int) -> String {
        String.localizedStringWithFormat(NSLocalizedString("processing.timeLeftSeconds", comment: ""), seconds)
    }

    static func timeLeftSecondsAccessibility(_ seconds: Int) -> String {
        String.localizedStringWithFormat(
            NSLocalizedString("processing.timeLeftSecondsAccessibility", comment: ""), seconds)
    }
}
#endif
