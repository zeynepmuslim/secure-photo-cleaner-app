//
//  SnapshotTests.swift
//  PurgioTests
//
//  Snapshot tests for every preview state in `PreviewCatalog` (pointfreeco/swift-snapshot-testing).
//  - Screens: full screen on the iPhone 18 Pro Max simulator, and on the iPhone Duo's inner and cover displays, in
//    light and dark.
//  - Views: their preview size, in light and dark, on the iPhone only (they're the same on any device).
//  Images are rendered by `SnapshotRenderer` (real window + drawHierarchy, 1x); the library compares and stores them.
//  References live in `TestSnapshots/SnapshotTests/` at the repo root, outside every target, so no bundle copies
//  them; git ignores them and each machine keeps its own (`Scripts/snapshots.sh record|verify`).
//  `<Group>_<state-slug>.<style>.png` on the iPhone, `<Group>_<state-slug>.duo-inner-<style>.jpg` /
//  `.duo-cover-<style>.jpg` on the Duo (compact JPEGs).
//  Missing references are recorded on the first run (that run fails, so a recording is never mistaken for a pass);
//  set `SNAPSHOT_TESTING_RECORD=all` to re-record everything. `Scripts/test.sh` skips this suite: run it only when
//  asked, with `-only-testing:PurgioTests/SnapshotTests -testLanguage en -testRegion US` (references are English).
//

import UIKit
import Testing
import SnapshotTesting
@testable import Purgio

/// Serialized: every case renders in a window on the same scene and may switch animations off, so cases must not
/// interleave at their `await`s.
@MainActor
@Suite("Snapshots", .serialized)
struct SnapshotTests {

    /// Screens that animate on their own, snapshotted with animations off:
    /// - Home's storage card shimmers while it scans,
    /// - Settings' storage bar grows to its values,
    /// - the storage sheet's scanning bar and values cross-dissolve,
    /// - the tip jar's failed state presents an alert, and its glass send button (like onboarding's "Got it") was
    ///   caught mid-fade,
    /// - the launch splash and the Similar help sheet's idle loop (`LaunchSplash`, `SimilarPhotosHelp`), once they
    ///   join the catalog.
    /// Keep this list to the screens that need it; every other screen renders with animations on.
    private static let screensDisablingAnimations: Set<String> = [
        "Home", "Settings", "StorageAnalysisSheet", "TipJar", "Onboarding", "LaunchSplash", "SimilarPhotosHelp"
    ]

    /// States left out, as "<Group>/<state>", each with its reason. Remove one once its reason is gone.
    /// - LuckyPicker (both states): the wheel spins to a random pick (`SystemRandomNumberGenerator`) in
    ///   `viewDidAppear`, so every run lands elsewhere; even with no months the filter column's neighboring rows
    ///   change. It needs a seeded generator seam on the preview init.
    private static let skippedStates: Set<String> = [
        "LuckyPicker/Months", "LuckyPicker/No months"
    ]

    /// Views that move on their own: the storage cards' shimmer skeletons and the scan meter's fills.
    private static let viewsDisablingAnimations: Set<String> = [
        "StorageAnalysisLiteView", "StorageAnalysisView", "ScanMeterView"
    ]

    private static let precision: Float = 0.995
    private static let perceptualPrecision: Float = 0.95

    /// References are English; a run in the simulator's own language would record or compare other text.
    private static let languageHint = "Snapshot references are English: run with -testLanguage en -testRegion US."

    /// `TestSnapshots/SnapshotTests/` at the repo root. Not the library's default `__Snapshots__` next to this file:
    /// that folder would sit in the synchronized `PurgioTests` group, and Xcode copies its images into the test bundle.
    private static let referenceDirectory: String = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()   // Snapshots
        .deletingLastPathComponent()   // PurgioTests
        .deletingLastPathComponent()   // repo root
        .appendingPathComponent("TestSnapshots/SnapshotTests", isDirectory: true)
        .path

    /// `TestSnapshots/Failures/` at the repo root: where a failing render goes, for `Scripts/snapshots.sh diff`.
    /// Not the library's default (the test host's tmp folder), which keeps every earlier run's failures.
    private static let failureDirectory: String = URL(fileURLWithPath: referenceDirectory)
        .deletingLastPathComponent()
        .appendingPathComponent("Failures", isDirectory: true)
        .path

    /// Empties `failureDirectory` once per test run (Xcode or the script) and points the library at it, so the folder
    /// holds only this run's failures. A static: the suite is created again for every case.
    private static let failureDirectoryPrepared: Void = {
        try? FileManager.default.removeItem(atPath: failureDirectory)
        setenv("SNAPSHOT_ARTIFACTS", failureDirectory, 1)
    }()

    /// `assertSnapshot` against `referenceDirectory`
    private func assertReference<Format>(
        of image: UIImage,
        as snapshotting: Snapshotting<UIImage, Format>,
        named name: String,
        testName: String,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        _ = Self.failureDirectoryPrepared
        if let failure = verifySnapshot(
            of: image,
            as: snapshotting,
            named: name,
            snapshotDirectory: Self.referenceDirectory,
            testName: testName
        ) {
            Issue.record(Comment(rawValue: failure), sourceLocation: sourceLocation)
        }
    }

    @Test("Screens", arguments: PreviewCatalog.screens.map(\.name))
    func screens(_ screen: String) async throws {
        try #require(Bundle.main.preferredLocalizations.first == "en", Comment(rawValue: Self.languageHint))
        let device = try #require(SnapshotRenderer.snapshotDevice(), Comment(rawValue: SnapshotRenderer.snapshotDeviceHint))
        let group = try #require(PreviewCatalog.screens.first { $0.name == screen })
        for state in group.states where !Self.skippedStates.contains("\(group.name)/\(state.name)") {
            for style in SnapshotStyle.allCases {
                let image = try await SnapshotRenderer.image(
                    of: state.make(),
                    style: style,
                    disablingAnimations: Self.screensDisablingAnimations.contains(group.name)
                )
                let testName = "\(group.name)_\(state.name.snapshotSlug)"
                if let tag = device.referenceTag {
                    assertReference(
                        of: image,
                        as: .compactImage(precision: Self.precision, perceptualPrecision: Self.perceptualPrecision),
                        // The library turns a dot in the name into a dash; spell it so.
                        named: "\(tag)-\(style.rawValue)",
                        testName: testName
                    )
                } else {
                    assertReference(
                        of: image,
                        as: .image(precision: Self.precision, perceptualPrecision: Self.perceptualPrecision),
                        named: style.rawValue,
                        testName: testName
                    )
                }
            }
        }
    }

    /// Views have fixed sizes, so a second device would only repeat them.
    @Test("Views", .enabled(if: !SnapshotDevice.isOnDuoSimulator), arguments: PreviewCatalog.views.map(\.name))
    func views(_ viewName: String) async throws {
        try #require(Bundle.main.preferredLocalizations.first == "en", Comment(rawValue: Self.languageHint))
        try #require(
            SnapshotRenderer.snapshotDevice() == .iPhone,
            Comment(rawValue: SnapshotRenderer.snapshotDeviceHint)
        )
        let group = try #require(PreviewCatalog.views.first { $0.name == viewName })
        for state in group.states where !Self.skippedStates.contains("\(group.name)/\(state.name)") {
            for style in SnapshotStyle.allCases {
                let image = try await SnapshotRenderer.image(
                    of: state.make(),
                    size: state.size,
                    style: style,
                    disablingAnimations: Self.viewsDisablingAnimations.contains(group.name)
                )
                assertReference(
                    of: image,
                    as: .image(precision: Self.precision, perceptualPrecision: Self.perceptualPrecision),
                    named: style.rawValue,
                    testName: "\(group.name)_\(state.name.snapshotSlug)"
                )
            }
        }
    }
}

enum SnapshotStyle: String, CaseIterable, Sendable {
    case light
    case dark

    var userInterfaceStyle: UIUserInterfaceStyle {
        self == .light ? .light : .dark
    }
}

private extension String {
    /// "Counts, nothing saved" → "counts-nothing-saved", for snapshot file names.
    var snapshotSlug: String {
        lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: "-")
    }
}
