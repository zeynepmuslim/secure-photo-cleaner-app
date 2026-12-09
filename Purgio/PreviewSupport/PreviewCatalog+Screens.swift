//
//  PreviewCatalog+Screens.swift
//  Purgio
//
//  Created by ZeynepMüslim on 08.12.2026.
//  Debug only (PreviewSupport is excluded from Release).
//

#if DEBUG
import UIKit

// Screens fill the device (or the `#Preview`'s fixed layout); none of them touches PhotoKit or the app's real
// stores.
extension PreviewCatalog {

    // MARK: - Home

    static let home = ScreenPreviewGroup(name: "Home", states: [
        ScreenPreview(name: "Fresh") {
            HomeViewController(preview: .init(
                storage: .loaded(PreviewSamples.storageFresh),
                dashboard: PreviewSamples.dashboardMotivation,
                resumeItems: []
            )).inPreviewNavigation()
        },
        ScreenPreview(name: "In progress") {
            HomeViewController(preview: .init(
                storage: .loaded(PreviewSamples.storageFresh),
                dashboard: PreviewSamples.dashboardAnalytics,
                resumeItems: [
                    resumeItem(monthKey: "2025-08", deleted: 5, kept: 13, stored: 3, total: 29, reviewed: 21),
                    resumeItem(monthKey: "2025-03", deleted: 2, kept: 6, stored: 0, total: 41, reviewed: 8)
                ]
            )).inPreviewNavigation()
        },
        ScreenPreview(name: "Scanning") {
            HomeViewController(preview: .init(
                storage: PreviewSamples.storageScanning,
                dashboard: PreviewSamples.dashboardResume,
                resumeItems: []
            )).inPreviewNavigation()
        }
    ])

    private static func resumeItem(
        monthKey: String, deleted: Int, kept: Int, stored: Int, total: Int, reviewed: Int
    ) -> HomeResumeItem {
        HomeResumeItem(
            key: monthKey, mediaType: .image,
            title: DateFormatterManager.shared.displayMonth(fromMonthKey: monthKey),
            isYear: false, deleted: deleted, kept: kept, stored: stored, total: total, reviewed: reviewed,
            yearMonths: [])
    }

    static let luckyPicker = ScreenPreviewGroup(name: "LuckyPicker", states: [
        ScreenPreview(name: "Months") {
            let stores = PreviewStores(.active)
            let months = LuckyPickerSheetViewController.PreviewMonths(
                photos: [
                    luckyMonth("2025-09", total: 64),
                    luckyMonth(PreviewStores.monthInProgress, total: 29),
                    luckyMonth(PreviewStores.monthDone, total: 12),
                    luckyMonth("2025-03", total: 41)
                ],
                videos: [luckyMonth("2025-09", total: 6), luckyMonth("2025-05", total: 3)],
                subtypeCounts: [.screenshots: ["2025-09": 12, "2025-03": 5]]
            )
            return LuckyPickerSheetViewController(previewMonths: months, reviewProgressStore: stores.progress)
        },
        // Every month done: Go is disabled
        ScreenPreview(name: "No months") {
            LuckyPickerSheetViewController(
                previewMonths: .init(photos: [], videos: []),
                reviewProgressStore: PreviewStores(.fresh).progress)
        }
    ])

    private static func luckyMonth(_ key: String, total: Int) -> LuckyPickerSheetViewController.MonthOption {
        LuckyPickerSheetViewController.MonthOption(
            key: key, title: DateFormatterManager.shared.displayMonth(fromMonthKey: key), totalCount: total)
    }

    static let storageAnalysisSheet = ScreenPreviewGroup(name: "StorageAnalysisSheet", states: [
        ScreenPreview(name: "Loaded") {
            StorageAnalysisBottomSheet(previewState: .loaded(PreviewSamples.storageFresh))
        },
        ScreenPreview(name: "Scanning") {
            StorageAnalysisBottomSheet(previewState: PreviewSamples.storageScanning, progress: 40)
        },
        ScreenPreview(name: "Not analyzed") {
            StorageAnalysisBottomSheet(previewState: .idle)
        },
        ScreenPreview(name: "Error") {
            StorageAnalysisBottomSheet(previewState: PreviewSamples.storageError)
        }
    ])

    // MARK: - Settings

    static let settings = ScreenPreviewGroup(name: "Settings", states: [
        ScreenPreview(name: "Fresh") {
            settingsScreen(PreviewStores(.fresh), storage: .idle)
        },
        ScreenPreview(name: "Active") {
            settingsScreen(PreviewStores(.active), storage: .loaded(PreviewSamples.storageFresh))
        }
    ])

    @MainActor
    private static func settingsScreen(_ stores: PreviewStores, storage: StorageAnalysisState) -> UIViewController {
        let settings = SettingsViewController(
            settingsStore: stores.settings, statsStore: stores.stats, storedStore: stores.stored)
        settings.previewStorageState = storage
        return settings.inPreviewNavigation()
    }

    static let tipJar = ScreenPreviewGroup(name: "TipJar", states: [
        ScreenPreview(name: "Normal") { TipJarViewController(previewState: .normal) },
        ScreenPreview(name: "Internet gate") { TipJarViewController(previewState: .gate) },
        ScreenPreview(name: "Success") { TipJarViewController(previewState: .success) },
        ScreenPreview(name: "Failed") { TipJarViewController(previewState: .failed) }
    ])

    // MARK: - Startup

    static let photoAccess = ScreenPreviewGroup(name: "PhotoAccess", states: [
        ScreenPreview(name: "Ask") { AskPermissionBoardingViewController() },
        // Settings' read-only privacy sheet
        ScreenPreview(name: "No action") { AskPermissionBoardingViewController(status: .noAction) }
    ])

    static let onboarding = ScreenPreviewGroup(name: "Onboarding", states: [
        ScreenPreview(name: "Compact width") { OnboardingPreviewHost(isRegularWidth: false) },
        // The Duo's inner display: a sideways sheet in regular width
        ScreenPreview(name: "Regular width") { OnboardingPreviewHost(isRegularWidth: true) }
    ])

    // MARK: - Empty and finished states

    /// `EmptyStateView` fills its screen: its actions rest on the safe area's baseline
    static let emptyStateView = ScreenPreviewGroup(name: "EmptyStateView", states: [
        ScreenPreview(name: "Stamp and buttons") {
            emptyState { view in
                view.configure(
                    hero: .stamp,
                    title: Strings.allCleanedTitle,
                    message: Strings.emptyHint,
                    actionTitle: Strings.reviewAnother,
                    actionIcon: "play.fill",
                    onAction: {},
                    secondaryTitle: Strings.done,
                    onSecondary: {})
            }
        },
        ScreenPreview(name: "Symbol") {
            emptyState { view in
                view.configure(
                    hero: .symbol("trash"),
                    title: Strings.yourDeleteBin,
                    message: Strings.emptyHint,
                    actionTitle: Strings.reviewPhotos,
                    actionIcon: "play.fill",
                    onAction: {})
            }
        },
        ScreenPreview(name: "With accessory") {
            emptyState { view in
                let split = ReviewSplitCardView()
                split.configure(deleted: 21, kept: 63, stored: 8)
                view.configure(
                    hero: .stamp,
                    title: Strings.allCleanedTitle,
                    message: Strings.emptyHint,
                    accessory: split,
                    actionTitle: Strings.continueTitle,
                    onAction: {},
                    secondaryTitle: Strings.done,
                    onSecondary: {})
            }
        },
        // The small centered stack no screen uses any more
        ScreenPreview(name: "Legacy stack") {
            emptyState { view in
                view.configure(
                    icon: "trash.slash",
                    title: Strings.emptyMessage,
                    message: Strings.yourDeleteBin,
                    actionTitle: Strings.getStarted,
                    onAction: {})
            }
        }
    ])

    @MainActor
    private static func emptyState(_ configure: (EmptyStateView) -> Void) -> UIViewController {
        let controller = UIViewController()
        controller.view.backgroundColor = .mainBackground
        let emptyState = EmptyStateView(frame: controller.view.bounds)
        emptyState.translatesAutoresizingMaskIntoConstraints = false
        controller.view.addSubview(emptyState)
        NSLayoutConstraint.activate([
            emptyState.topAnchor.constraint(equalTo: controller.view.topAnchor),
            emptyState.bottomAnchor.constraint(equalTo: controller.view.bottomAnchor),
            emptyState.leadingAnchor.constraint(equalTo: controller.view.safeAreaLayoutGuide.leadingAnchor),
            emptyState.trailingAnchor.constraint(equalTo: controller.view.safeAreaLayoutGuide.trailingAnchor)
        ])
        configure(emptyState)
        emptyState.show(animated: false)
        return controller
    }
}

/// Hosts the onboarding guide, optionally in regular width (the Duo's inner display), as its sheet would.
private final class OnboardingPreviewHost: UIViewController {
    private let isRegularWidth: Bool

    init(isRegularWidth: Bool) {
        self.isRegularWidth = isRegularWidth
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        let guide = OnboardingViewController()
        if isRegularWidth {
            if #available(iOS 17.0, *) {
                guide.traitOverrides.horizontalSizeClass = .regular
            } else {
                setOverrideTraitCollection(UITraitCollection(horizontalSizeClass: .regular), forChild: guide)
            }
        }
        addChild(guide)
        guide.view.translatesAutoresizingMaskIntoConstraints = false
        guide.view.backgroundColor = .mainBackground
        view.addSubview(guide.view)
        NSLayoutConstraint.activate([
            guide.view.topAnchor.constraint(equalTo: view.topAnchor),
            guide.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            guide.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            guide.view.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        guide.didMove(toParent: self)
    }
}
// MARK: - Strings

private enum Strings {
    static let allCleanedTitle = NSLocalizedString("deleteBin.allCleanedTitle", comment: "")
    static let emptyHint = NSLocalizedString("deleteBin.emptyHint", comment: "")
    static let reviewAnother = NSLocalizedString("deleteBin.reviewAnother", comment: "")
    static let done = NSLocalizedString("deleteBin.done", comment: "")
    static let yourDeleteBin = NSLocalizedString("deleteBin.yourDeleteBin", comment: "")
    static let reviewPhotos = NSLocalizedString("deleteBin.reviewPhotos", comment: "")
    static let continueTitle = NSLocalizedString("filterCards.continue", comment: "")
    static let emptyMessage = NSLocalizedString("deleteBin.emptyMessage", comment: "")
    static let getStarted = NSLocalizedString("dashboard.getStarted", comment: "")
}
#endif
