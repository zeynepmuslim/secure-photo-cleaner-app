//
//  PreviewCatalog.swift
//  Purgio
//
//  Created by ZeynepMüslim on 08.12.2026.
//  Debug only (PreviewSupport is excluded from Release).
//

#if DEBUG
import UIKit

/// One state of a screen, built from sample data. `#Preview`s and the snapshot tests both use the catalog, so every
/// state you can preview is also snapshot-tested.
struct ScreenPreview {
    let name: String
    let make: @MainActor () -> UIViewController
}

/// One state of a view, at the size it's previewed and snapshotted at.
struct ViewPreview {
    let name: String
    let size: CGSize
    let make: @MainActor () -> UIView
}

struct ScreenPreviewGroup {
    let name: String
    let states: [ScreenPreview]

    @MainActor
    func make(_ state: String) -> UIViewController {
        guard let preview = states.first(where: { $0.name == state }) else {
            preconditionFailure("No preview named \(state) for \(name)")
        }
        return preview.make()
    }
}

struct ViewPreviewGroup {
    let name: String
    let states: [ViewPreview]

    @MainActor
    func make(_ state: String) -> UIView {
        guard let preview = states.first(where: { $0.name == state }) else {
            preconditionFailure("No preview named \(state) for \(name)")
        }
        return preview.make()
    }
}

/// Every preview state in the app. Add a state here, then a `#Preview` that calls `make(_:)` with the state's
/// size as `traits: .fixedLayout`; the snapshot tests pick it up automatically.
/// Groups live in `PreviewCatalog+Views.swift` and `PreviewCatalog+Screens.swift`.
enum PreviewCatalog {

    static let screens: [ScreenPreviewGroup] = [
        home, settings, luckyPicker, tipJar, photoAccess, onboarding, storageAnalysisSheet, emptyStateView
    ]

    static let views: [ViewPreviewGroup] = [
        dashboardCard, filterCard, monthProgressRowView, progressOverviewView, progressSummaryCardView,
        reviewSplitCardView, scanMeterView, impactTilesView, settingsInfoCardView, storageAnalysisLiteView,
        storageAnalysisView, storageLedgerRowView, similarSetCardView, similarPhotoThumbnailView
    ]
}
#endif
