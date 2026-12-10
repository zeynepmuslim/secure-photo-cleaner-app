//
//  PreviewCatalog+Views.swift
//  Purgio
//
//  Created by ZeynepMüslim on 08.12.2026.
//  Debug only (PreviewSupport is excluded from Release).
//

#if DEBUG
import UIKit

// Sizes follow a 402pt-wide iPhone: content cards are 362pt wide (20pt screen padding), shown with 16pt of their
// screen's background around them.
extension PreviewCatalog {

    // MARK: - Home

    static let dashboardCard = ViewPreviewGroup(name: "DashboardCard", states: [
        ViewPreview(name: "Motivation", size: CGSize(width: 394, height: 222)) {
            dashboard(PreviewSamples.dashboardMotivation)
        },
        ViewPreview(name: "Analytics", size: CGSize(width: 394, height: 222)) {
            dashboard(PreviewSamples.dashboardAnalytics)
        },
        ViewPreview(name: "Resume", size: CGSize(width: 394, height: 222)) {
            dashboard(PreviewSamples.dashboardResume)
        },
        // Under `CompactContentWidth.fullWidthCard`: a 375pt iPhone's card
        ViewPreview(name: "Compact", size: CGSize(width: 367, height: 222)) {
            dashboard(PreviewSamples.dashboardMotivation)
        }
    ])

    @MainActor
    private static func dashboard(_ content: DashboardCardContent) -> UIView {
        let card = DashboardCard()
        card.configure(with: content) { _ in }
        return PreviewSamples.onBackground(card)
    }

    static let filterCard = ViewPreviewGroup(name: "FilterCard", states: [
        ViewPreview(name: "Tile in progress", size: CGSize(width: 208, height: 202)) {
            filterCard(
                icon: "photo.on.rectangle.angled", title: Strings.similarTitle,
                tint: FilterCard.CardColor.similar, style: .tile
            ) { $0.setProgress(deleted: 8, kept: 10, stored: 3, total: 50, reviewed: 21, isFinished: false) }
        },
        ViewPreview(name: "Tile finished", size: CGSize(width: 208, height: 202)) {
            filterCard(
                icon: "camera.viewfinder", title: Strings.screenshotsTitle,
                tint: FilterCard.CardColor.screenshots, style: .tile
            ) { $0.setProgress(deleted: 0, kept: 0, stored: 0, total: 0, reviewed: 0, isFinished: true) }
        },
        ViewPreview(name: "Tile not started", size: CGSize(width: 208, height: 202)) {
            filterCard(
                icon: "eye.slash", title: Strings.eyesClosedTitle,
                tint: FilterCard.CardColor.similar, style: .tile
            ) { $0.setProgress(deleted: 0, kept: 0, stored: 0, total: 40, reviewed: 0, isFinished: false) }
        },
        // An iPhone SE's tile row: too short for a two-line title under the top row
        ViewPreview(name: "Tile tight", size: CGSize(width: 208, height: 142)) {
            filterCard(
                icon: "photo.on.rectangle.angled", title: Strings.similarTitle,
                tint: FilterCard.CardColor.similar, style: .tile
            ) { $0.setProgress(deleted: 8, kept: 10, stored: 3, total: 50, reviewed: 21, isFinished: false) }
        },
        ViewPreview(name: "Row", size: CGSize(width: 394, height: 132)) {
            filterCard(
                icon: "photo.on.rectangle", title: Strings.allPhotosTitle,
                tint: FilterCard.CardColor.allPhotos, style: .row
            ) { $0.setProgress(deleted: 0, kept: 0, stored: 0, total: 92, reviewed: 0, isFinished: false) }
        },
        ViewPreview(name: "Link", size: CGSize(width: 208, height: 128)) {
            filterCard(icon: "photo.fill", title: Strings.photosTitle, tint: .photo100, style: .link) {
                $0.allowsTallVariant = true
            }
        },
        ViewPreview(name: "Link tall", size: CGSize(width: 208, height: 182)) {
            filterCard(icon: "video.fill", title: Strings.videosTitle, tint: .video100, style: .link) {
                $0.allowsTallVariant = true
            }
        }
    ])

    @MainActor
    private static func filterCard(
        icon: String,
        title: String,
        tint: UIColor,
        style: FilterCard.Style,
        setUp: (FilterCard) -> Void
    ) -> UIView {
        let card = FilterCard()
        card.configure(icon: icon, title: title, tintColor: tint, style: style)
        setUp(card)
        return PreviewSamples.onBackground(card)
    }

    // MARK: - Month progress

    /// Month and year rows as the months list shows them, on their card's color
    static let monthProgressRowView = ViewPreviewGroup(name: "MonthProgressRowView", states: [
        ViewPreview(name: "Not started", size: CGSize(width: 394, height: 110)) {
            monthRow(title: "2025-09", deleted: 0, kept: 0, stored: 0, total: 64, reviewed: 0)
        },
        ViewPreview(name: "In progress", size: CGSize(width: 394, height: 110)) {
            monthRow(title: "2025-08", deleted: 5, kept: 13, stored: 3, total: 29, reviewed: 21)
        },
        ViewPreview(name: "Done", size: CGSize(width: 394, height: 110)) {
            monthRow(title: "2025-07", deleted: 4, kept: 8, stored: 0, total: 12, reviewed: 12)
        },
        ViewPreview(name: "Year", size: CGSize(width: 394, height: 110)) {
            let row = MonthProgressRowView()
            row.configure(
                title: "2019", deleted: 0, kept: 0, stored: 0, total: 23, reviewed: 0,
                notStartedSubtitle: Strings.yearItemsCount(23))
            return PreviewSamples.pinnedWidth(row, background: .cardBackground)
        }
    ])

    @MainActor
    private static func monthRow(
        title monthKey: String, deleted: Int, kept: Int, stored: Int, total: Int, reviewed: Int
    ) -> UIView {
        let row = MonthProgressRowView()
        row.configure(
            title: DateFormatterManager.shared.displayMonth(fromMonthKey: monthKey),
            deleted: deleted, kept: kept, stored: stored, total: total, reviewed: reviewed,
            notStartedSubtitle: Strings.photosToReview(total))
        return PreviewSamples.pinnedWidth(row, background: .cardBackground)
    }

    /// The Duo inner display's overview card
    static let progressOverviewView = ViewPreviewGroup(name: "ProgressOverviewView", states: [
        ViewPreview(name: "In progress", size: CGSize(width: 394, height: 512)) {
            overview(PreviewSamples.overviewInProgress)
        },
        ViewPreview(name: "Done", size: CGSize(width: 394, height: 512)) {
            overview(PreviewSamples.overviewDone)
        },
        ViewPreview(name: "No total", size: CGSize(width: 394, height: 512)) {
            overview(PreviewSamples.overviewNoTotal)
        }
    ])

    @MainActor
    private static func overview(_ state: ProgressOverviewState) -> UIView {
        let view = ProgressOverviewView()
        view.update(with: state)
        return PreviewSamples.onBackground(view)
    }

    static let progressSummaryCardView = ViewPreviewGroup(name: "ProgressSummaryCardView", states: [
        ViewPreview(name: "In progress", size: CGSize(width: 394, height: 200)) {
            summaryCard(PreviewSamples.overviewInProgress)
        },
        ViewPreview(name: "Not started", size: CGSize(width: 394, height: 200)) {
            summaryCard(PreviewSamples.overviewNotStarted)
        },
        ViewPreview(name: "Done", size: CGSize(width: 394, height: 200)) {
            summaryCard(PreviewSamples.overviewDone)
        },
        ViewPreview(name: "No total", size: CGSize(width: 394, height: 200)) {
            summaryCard(PreviewSamples.overviewNoTotal)
        },
        // A short column (iPhone SE)
        ViewPreview(name: "Compact", size: CGSize(width: 367, height: 140)) {
            summaryCard(PreviewSamples.overviewInProgress, isCompact: true)
        }
    ])

    @MainActor
    private static func summaryCard(_ state: ProgressOverviewState, isCompact: Bool = false) -> UIView {
        let card = ProgressSummaryCardView()
        card.isCompact = isCompact
        card.update(with: state)
        return PreviewSamples.pinnedWidth(card)
    }

    static let reviewSplitCardView = ViewPreviewGroup(name: "ReviewSplitCardView", states: [
        ViewPreview(name: "Split", size: CGSize(width: 394, height: 140)) {
            let card = ReviewSplitCardView()
            card.configure(deleted: 21, kept: 63, stored: 8)
            return PreviewSamples.pinnedWidth(card)
        },
        // Narrow and with long counts: the names hide
        ViewPreview(name: "Narrow", size: CGSize(width: 300, height: 140)) {
            let card = ReviewSplitCardView()
            card.configure(deleted: 12_840, kept: 63_210, stored: 8_005)
            return PreviewSamples.pinnedWidth(card)
        }
    ])

    // MARK: - Filter loading

    static let scanMeterView = ViewPreviewGroup(name: "ScanMeterView", states: [
        ViewPreview(name: "Starting", size: CGSize(width: 402, height: 380)) {
            scanMeter(PreviewSamples.scanStarting)
        },
        ViewPreview(name: "Checking", size: CGSize(width: 402, height: 380)) {
            scanMeter(PreviewSamples.scanChecking)
        },
        ViewPreview(name: "Done", size: CGSize(width: 402, height: 380)) {
            scanMeter(PreviewSamples.scanDone)
        },
        ViewPreview(name: "Compact", size: CGSize(width: 375, height: 280)) {
            scanMeter(PreviewSamples.scanChecking, isCompact: true)
        }
    ])

    @MainActor
    private static func scanMeter(_ state: ScanMeterState, isCompact: Bool = false) -> UIView {
        let meter = ScanMeterView()
        meter.isCompact = isCompact
        meter.update(with: state, animated: false)
        return PreviewSamples.centered(meter)
    }

    // MARK: - Settings

    static let impactTilesView = ViewPreviewGroup(name: "ImpactTilesView", states: [
        ViewPreview(name: "Nothing yet", size: CGSize(width: 394, height: 240)) {
            impactTiles(saved: 0, stored: 0, reviewed: 0)
        },
        ViewPreview(name: "Counts, nothing saved", size: CGSize(width: 394, height: 200)) {
            impactTiles(saved: 0, stored: 3, reviewed: 1240)
        },
        ViewPreview(name: "Saved", size: CGSize(width: 394, height: 200)) {
            impactTiles(saved: 248_630_000_000, stored: 4812, reviewed: 31407)
        },
        ViewPreview(name: "Large numbers", size: CGSize(width: 394, height: 200)) {
            impactTiles(saved: 1_240_000_000_000, stored: 12345, reviewed: 128904)
        },
        // Too narrow for the tiles side by side: they stack
        ViewPreview(name: "Narrow", size: CGSize(width: 367, height: 300)) {
            impactTiles(saved: 1_240_000_000_000, stored: 12345, reviewed: 128904)
        }
    ])

    @MainActor
    private static func impactTiles(saved: Int64, stored: Int, reviewed: Int) -> UIView {
        let card = ImpactTilesView()
        card.configure(spaceSavedBytes: saved, storedCount: stored, reviewedCount: reviewed)
        return PreviewSamples.pinnedWidth(card)
    }

    static let settingsInfoCardView = ViewPreviewGroup(name: "SettingsInfoCardView", states: [
        ViewPreview(name: "Privacy", size: CGSize(width: 394, height: 150)) {
            settingsInfoCard(SettingsInfoCardConfig(
                iconName: "lock.shield", iconColor: .systemBlue,
                title: Strings.privacyTitle, subtitle: Strings.privacyText))
        },
        ViewPreview(name: "Store", size: CGSize(width: 394, height: 150)) {
            settingsInfoCard(SettingsInfoCardConfig(
                iconName: "archivebox.fill", iconColor: .systemYellow,
                title: Strings.storeTitle, subtitle: Strings.storeText))
        },
        ViewPreview(name: "Transparency", size: CGSize(width: 394, height: 190)) {
            settingsInfoCard(SettingsInfoCardConfig(
                iconName: "checkmark.shield.fill", iconColor: .systemGreen,
                title: Strings.transparencyTitle, subtitle: Strings.transparencyText,
                themeColor: .systemGreen, buttonTitle: Strings.viewSourceCode, buttonImageName: "GitHub_Invertocat"))
        },
        ViewPreview(name: "Support", size: CGSize(width: 394, height: 190)) {
            settingsInfoCard(SettingsInfoCardConfig(
                iconName: "heart.fill", iconColor: .tipJarRed100,
                title: Strings.supportTitle, subtitle: Strings.supportText,
                themeColor: .tipJarRed100, buttonTitle: Strings.supportButton, buttonIconName: "sparkles"))
        },
        ViewPreview(name: "Language", size: CGSize(width: 394, height: 174)) {
            settingsInfoCard(SettingsInfoCardConfig(
                iconName: "globe", iconColor: .systemBlue,
                title: Strings.languageTitle, subtitle: Bundle.main.appLanguageList,
                themeColor: .systemBlue, buttonTitle: Strings.languageButton, buttonIconName: "gear"))
        }
    ])

    @MainActor
    private static func settingsInfoCard(_ config: SettingsInfoCardConfig) -> UIView {
        PreviewSamples.pinnedWidth(SettingsInfoCardView(config: config))
    }

    // MARK: - Storage

    static let storageAnalysisLiteView = ViewPreviewGroup(name: "StorageAnalysisLiteView", states: [
        ViewPreview(name: "Loading", size: CGSize(width: 394, height: 192)) {
            storageLite(.loading)
        },
        ViewPreview(name: "Loaded", size: CGSize(width: 394, height: 192)) {
            storageLite(.loaded(PreviewSamples.storageFresh))
        },
        ViewPreview(name: "Stale", size: CGSize(width: 394, height: 192)) {
            storageLite(.loaded(PreviewSamples.storageStale))
        },
        ViewPreview(name: "Saved", size: CGSize(width: 394, height: 192)) {
            storageLite(.loaded(PreviewSamples.storageFresh), savedBytes: 15_000_000_000)
        },
        ViewPreview(name: "Scanning", size: CGSize(width: 394, height: 192)) {
            storageLite(PreviewSamples.storageScanning, progress: 65)
        },
        ViewPreview(name: "iCloud", size: CGSize(width: 394, height: 192)) {
            storageLite(.loaded(PreviewSamples.storageICloud))
        },
        ViewPreview(name: "Idle", size: CGSize(width: 394, height: 192)) {
            storageLite(.idle)
        },
        ViewPreview(name: "Error", size: CGSize(width: 394, height: 192)) {
            storageLite(PreviewSamples.storageError)
        },
        // Under `CompactContentWidth.fullWidthCard`: the compact header and legend
        ViewPreview(name: "Compact", size: CGSize(width: 367, height: 192)) {
            storageLite(.loaded(PreviewSamples.storageFresh))
        }
    ])

    @MainActor
    private static func storageLite(
        _ state: StorageAnalysisState, savedBytes: Int64? = nil, progress: Int? = nil
    ) -> UIView {
        let view = StorageAnalysisLiteView()
        // Always an override: without one the card reads `StatsStore.shared`, the simulator's real data
        view.setDebugSavedBytesOverride(savedBytes ?? 0)
        view.update(with: state)
        if let progress { view.setDebugProgress(phase: "photos", progress: progress) }
        return PreviewSamples.onBackground(view)
    }

    /// Settings' storage card
    static let storageAnalysisView = ViewPreviewGroup(name: "StorageAnalysisView", states: [
        ViewPreview(name: "Loading", size: CGSize(width: 394, height: 360)) {
            storageCard(.loading)
        },
        ViewPreview(name: "Loaded", size: CGSize(width: 394, height: 360)) {
            storageCard(.loaded(PreviewSamples.storageFresh))
        },
        ViewPreview(name: "Stale", size: CGSize(width: 394, height: 360)) {
            storageCard(.loaded(PreviewSamples.storageStale))
        },
        ViewPreview(name: "iCloud saved", size: CGSize(width: 394, height: 360)) {
            storageCard(.loaded(PreviewSamples.storageICloud), savedBytes: 8_000_000_000)
        },
        ViewPreview(name: "Idle", size: CGSize(width: 394, height: 360)) {
            storageCard(.idle)
        },
        ViewPreview(name: "Error", size: CGSize(width: 394, height: 360)) {
            storageCard(PreviewSamples.storageError)
        }
    ])

    @MainActor
    private static func storageCard(_ state: StorageAnalysisState, savedBytes: Int64? = nil) -> UIView {
        let view = StorageAnalysisView()
        // Always an override: without one the card reads `StatsStore.shared`, the simulator's real data
        view.setDebugSavedBytesOverride(savedBytes ?? 0)
        view.update(with: state)
        return PreviewSamples.pinnedWidth(view)
    }

    static let storageLedgerRowView = ViewPreviewGroup(name: "StorageLedgerRowView", states: [
        ViewPreview(name: "With count", size: CGSize(width: 372, height: 92)) {
            let row = StorageLedgerRowView()
            row.configure(
                color: .photo100, name: Strings.photosTitle,
                count: Strings.photoCount(4312),
                size: Int64(12_400_000_000).formattedBytes())
            return PreviewSamples.pinnedWidth(row, background: .cardBackground)
        },
        ViewPreview(name: "No count", size: CGSize(width: 372, height: 92)) {
            let row = StorageLedgerRowView()
            row.configure(
                color: .storageAvailable, name: Strings.available,
                count: nil, size: Int64(36_000_000_000).formattedBytes())
            return PreviewSamples.pinnedWidth(row, background: .cardBackground)
        }
    ])

    // MARK: - Similar photos

    /// Its photos come from PhotoKit, so the card shows its header and footer without them
    static let similarSetCardView = ViewPreviewGroup(name: "SimilarSetCardView", states: [
        ViewPreview(name: "Not confirmed", size: CGSize(width: 394, height: 262)) {
            similarSetCard(isConfirmed: false)
        },
        ViewPreview(name: "Confirmed", size: CGSize(width: 394, height: 96)) {
            similarSetCard(isConfirmed: true)
        }
    ])

    @MainActor
    private static func similarSetCard(isConfirmed: Bool) -> UIView {
        let card = SimilarSetCardView()
        card.configure(
            index: 2, signature: "preview", assets: [], bestAssetId: nil, states: [:],
            sizes: nil, isConfirmed: isConfirmed)
        return PreviewSamples.onBackground(card)
    }

    static let similarPhotoThumbnailView = ViewPreviewGroup(name: "SimilarPhotoThumbnailView", states: [
        ViewPreview(name: "Keep", size: CGSize(width: 104, height: 104)) { thumbnail(.keep, photo: 1) },
        ViewPreview(name: "Delete", size: CGSize(width: 104, height: 104)) { thumbnail(.delete, photo: 2) },
        ViewPreview(name: "Store", size: CGSize(width: 104, height: 104)) { thumbnail(.store, photo: 3) },
        ViewPreview(name: "Unmarked", size: CGSize(width: 104, height: 104)) { thumbnail(nil, photo: 4) }
    ])

    @MainActor
    private static func thumbnail(_ state: SimilarPhotoState?, photo: Int) -> UIView {
        let view = SimilarPhotoThumbnailView()
        view.grayscaleCacheKey = "preview-photo-\(photo)"
        view.image = .previewPhoto(photo)
        view.applyState(state)
        return PreviewSamples.onBackground(view)
    }
}
// MARK: - Strings

private enum Strings {
    static let similarTitle = NSLocalizedString("filterCards.similarTitle", comment: "")
    static let screenshotsTitle = NSLocalizedString("filterCards.screenshotsTitle", comment: "")
    static let eyesClosedTitle = NSLocalizedString("filterCards.eyesClosedTitle", comment: "")
    static let allPhotosTitle = NSLocalizedString("filterCards.allPhotosTitle", comment: "")
    static let photosTitle = NSLocalizedString("home.photosTitle", comment: "")
    static let videosTitle = NSLocalizedString("home.videosTitle", comment: "")
    static let available = NSLocalizedString("storageAnalysis.available", comment: "")
    static let privacyTitle = NSLocalizedString("settings.privacyTitle", comment: "")
    static let privacyText = NSLocalizedString("settings.privacyText", comment: "")
    static let storeTitle = NSLocalizedString("settings.storeTitle", comment: "")
    static let storeText = NSLocalizedString("settings.storeText", comment: "")
    static let transparencyTitle = NSLocalizedString("settings.transparencyTitle", comment: "")
    static let transparencyText = NSLocalizedString("settings.transparencyText", comment: "")
    static let viewSourceCode = NSLocalizedString("settings.viewSourceCode", comment: "")
    static let supportTitle = NSLocalizedString("settings.supportTitle", comment: "")
    static let supportText = NSLocalizedString("settings.supportText", comment: "")
    static let supportButton = NSLocalizedString("settings.supportButton", comment: "")
    static let languageTitle = NSLocalizedString("settings.languageTitle", comment: "")
    static let languageButton = NSLocalizedString("settings.languageButton", comment: "")

    static func yearItemsCount(_ count: Int) -> String {
        String.localizedStringWithFormat(NSLocalizedString("yearCell.itemsCount", comment: ""), count)
    }

    static func photosToReview(_ count: Int) -> String {
        String.localizedStringWithFormat(NSLocalizedString("monthCell.photosToReview", comment: ""), count)
    }

    static func photoCount(_ count: Int) -> String {
        String.localizedStringWithFormat(NSLocalizedString("storageSheet.photoCount", comment: ""), count)
    }
}
#endif
