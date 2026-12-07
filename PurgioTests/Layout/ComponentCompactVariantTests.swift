//
//  ComponentCompactVariantTests.swift
//  PurgioTests
//
//  Components pick their compact variants from their own size after layout; read by frames and fonts.
//

import UIKit
import Testing
@testable import Purgio

@MainActor
@Suite("Component compact variants")
struct ComponentCompactVariantTests {

    // MARK: - Full-width cards (350)

    @Test func dashboardCardIsCompactUnderTheFullWidthCardWidth() throws {
        let compact = try dashboardTitleSize(width: GeneralConstants.CompactContentWidth.fullWidthCard - 1)
        let regular = try dashboardTitleSize(width: GeneralConstants.CompactContentWidth.fullWidthCard)
        #expect(compact == 15)
        #expect(regular == 18)
    }

    private func dashboardTitleSize(width: CGFloat) throws -> CGFloat {
        let card = DashboardCard()
        let title = "Keep going"
        card.configure(
            with: DashboardCardContent(
                type: .motivation, icon: "sparkles", iconColor: .systemBlue, title: title,
                subtitle: "One month at a time.", action: .browsePhotos),
            actionHandler: { _ in })
        card.layOut(at: CGSize(width: width, height: 200))
        #expect(card.bounds.width == width)
        return try #require(card.label(withText: title)).font.pointSize
    }

    @Test func storageLiteHeaderStacksUnderTheFullWidthCardWidth() throws {
        let compact = try storageLiteHeader(width: GeneralConstants.CompactContentWidth.fullWidthCard - 1)
        let regular = try storageLiteHeader(width: GeneralConstants.CompactContentWidth.fullWidthCard)
        #expect(compact.axis == .vertical)
        #expect(compact.usageBelowTitle)
        #expect(regular.axis == .horizontal)
        #expect(!regular.usageBelowTitle)
    }

    private func storageLiteHeader(width: CGFloat) throws -> (axis: NSLayoutConstraint.Axis, usageBelowTitle: Bool) {
        let view = StorageAnalysisLiteView()
        view.update(with: .loaded(StorageAnalysisData(
            photosCount: 1_200, photosBytes: 12_000_000_000, videosCount: 80, videosBytes: 9_000_000_000,
            totalDeviceBytes: 128_000_000_000, availableBytes: 40_000_000_000, lastAnalysisDate: Date())))
        view.layOut(at: CGSize(width: width, height: 220))
        let titleRow = try #require(view.descendants(of: CardTitleRowView.self).first)
        let header = try #require(titleRow.superview as? UIStackView)
        let usage = try #require(header.arrangedSubviews.first { $0 !== titleRow })
        return (header.axis, usage.frame.minY >= titleRow.frame.maxY)
    }

    // MARK: - FilterCard .link

    @Test func linkCardGoesTallFrom110PointsWhenAllowed() throws {
        #expect(try linkTitleSize(height: 109, allowsTall: true) == 15)
        #expect(try linkTitleSize(height: 110, allowsTall: true) == 20)
        #expect(try linkTitleSize(height: 160, allowsTall: false) == 15)
    }

    private func linkTitleSize(height: CGFloat, allowsTall: Bool) throws -> CGFloat {
        let card = FilterCard()
        card.configure(icon: "photo", title: "Photos", tintColor: .photo100, style: .link)
        card.allowsTallVariant = allowsTall
        card.layOut(at: CGSize(width: GeneralConstants.CompactContentWidth.halfWidthCard, height: height))
        return try #require(card.label(withText: "Photos")).font.pointSize
    }

    // MARK: - Progress overview

    @Test func overviewNamesHideWhenTheRowIsTooNarrow() {
        #expect(visibleDecisionNames(maximumContentWidth: 600) == 3)
        #expect(visibleDecisionNames(maximumContentWidth: 200) == 0)
    }

    private func visibleDecisionNames(maximumContentWidth: CGFloat) -> Int {
        let content = ProgressOverviewContentView(style: .card)
        content.update(with: ProgressOverviewState(
            reviewed: 40, total: 92, deleted: 12_345, kept: 23_456, stored: 34_567, isVideo: false))
        content.maximumContentWidth = maximumContentWidth
        content.layOut(at: CGSize(width: maximumContentWidth, height: 164))
        let names: Set<String> = [CommonStrings.delete, CommonStrings.keep, CommonStrings.store]
        return content.descendants(of: UILabel.self)
            .filter { names.contains($0.text ?? "") && !$0.isHidden }
            .count
    }

    // MARK: - Scan meter

    @Test func scanMeterCompactCapsuleIsSmaller() throws {
        let meter = ScanMeterView()
        meter.layOut(at: CGSize(width: 320, height: 320))
        #expect(try #require(meter.descendants(of: ScanCapsuleView.self).first).frame.size
            == CGSize(width: 60, height: 250))
        meter.isCompact = true
        meter.layOut(at: CGSize(width: 320, height: 320))
        #expect(try #require(meter.descendants(of: ScanCapsuleView.self).first).frame.size
            == CGSize(width: 44, height: 170))
    }
}
