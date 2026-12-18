//
//  SegmentMinimumTests.swift
//  PurgioTests
//
//  A tiny non-zero share still shows: SegmentedBarView's 4pt and ReviewCapsuleView's band rule (a few swipes keep their true share).
//

import UIKit
import Testing
@testable import Purgio

@MainActor
@Suite("Segment minimums")
struct SegmentMinimumTests {

    private func segments(_ percentages: [CGFloat]) -> [SegmentedBarView.Segment] {
        percentages.map { SegmentedBarView.Segment(color: .systemBlue, percentage: $0) }
    }

    @Test func barSegmentsAreProportional() {
        #expect(SegmentedBarView.segmentWidths(segments([0.5, 0.25, 0.25]), barWidth: 200) == [100, 50, 50])
    }

    @Test func aTinyBarSegmentTakesFourPointsFromTheLargest() {
        let widths = SegmentedBarView.segmentWidths(segments([0.9, 0.001, 0, 0.099]), barWidth: 300)
        #expect(widths[1] == SegmentedBarView.minimumSegmentWidth)
        #expect(widths[2] == 0)
        #expect(abs(widths.reduce(0, +) - 300 * 1.0) < 0.001)
        #expect(abs(widths[0] - (270 - (4 - 0.3))) < 0.001)
    }

    @Test func barSegmentsByFrame() throws {
        let bar = SegmentedBarView()
        bar.layOut(at: CGSize(width: 300, height: 12))
        bar.configure(segments: segments([0.95, 0.002, 0.048]), animated: false)
        bar.layOut(at: CGSize(width: 300, height: 12))
        #expect(bar.bounds.width == 300)
        let second = try #require(bar.segmentStartX(at: 1))
        let third = try #require(bar.segmentStartX(at: 2))
        #expect(abs(second - (300 * 0.95 - (4 - 0.6))) < 0.001)
        #expect(abs(third - second - SegmentedBarView.minimumSegmentWidth) < 0.001)
    }

    /// Heights plus the 1pt gaps between visible segments
    private func drawnHeight(_ heights: [CGFloat], gap: CGFloat = 1) -> CGFloat {
        heights.reduce(0, +) + gap * CGFloat(heights.filter { $0 > 0 }.count - 1)
    }

    @Test func aTinyDecidedShareShowsButStaysSmall() {
        // 40pt capsule, bottom-up delete / keep / store / left, 1pt gaps between visible segments
        let heights = ReviewCapsuleView.segmentHeights(
            values: [1, 0, 2, 97], barHeight: 40, gap: 1, minimumHeight: 3)
        #expect(heights[1] == 0)
        #expect(heights[0] > 0)
        #expect(heights[2] > 0)
        // The decided band (its inner gap included) is the 3pt minimum, not 3pt a segment
        #expect(abs(heights[0] + heights[2] + 1 - 3) < 0.001)
        #expect(abs(drawnHeight(heights) - 40) < 0.001)
    }

    @Test func aFewSwipesKeepTheirTrueShare() {
        // November 2025: 22 items, 1 deleted, 2 kept, 1 stored
        let heights = ReviewCapsuleView.segmentHeights(
            values: [1, 2, 1, 18], barHeight: 40, gap: 1, minimumHeight: 3)
        #expect(heights[0] > 0 && heights[1] > 0 && heights[2] > 0)
        let band = heights[0] + heights[1] + heights[2] + 2
        #expect(abs(band - 39 * 4 / 22) < 1)
        #expect(abs(drawnHeight(heights) - 40) < 0.001)
    }

    @Test func whatsLeftKeepsItsMinimum() {
        let heights = ReviewCapsuleView.segmentHeights(
            values: [10, 5, 5, 2], barHeight: 40, gap: 1, minimumHeight: 3)
        #expect(heights[3] >= 3)
        #expect(abs(drawnHeight(heights) - 40) < 0.001)
    }

    @Test func aFinishedSplitStillRaisesTinySegments() {
        // Nothing left: the old rule, the largest pays for the minimums
        let heights = ReviewCapsuleView.segmentHeights(
            values: [1, 0, 97, 0], barHeight: 40, gap: 1, minimumHeight: 3)
        #expect(heights[0] == 3)
        #expect(abs(drawnHeight(heights) - 40) < 0.001)
    }

    @Test func theScanCapsuleKeepsItsTrueShareToo() {
        // ScanCapsuleView: 60×250, 5pt gaps, bottom-up found / other checked / left; 3 of 57 checked
        let heights = ReviewCapsuleView.segmentHeights(
            values: [1, 2, 54], barHeight: 250, gap: 5, minimumHeight: 3)
        #expect(heights[0] >= 3 && heights[1] >= 3)
        let band = heights[0] + heights[1] + 5
        #expect(abs(band - 245 * 3 / 57) < 1)
        #expect(abs(drawnHeight(heights, gap: 5) - 250) < 0.001)
    }

    @Test func aFullScanCapsuleHasNoTrack() {
        let heights = ReviewCapsuleView.segmentHeights(
            values: [5, 52, 0], barHeight: 250, gap: 5, minimumHeight: 3)
        #expect(heights[2] == 0)
        #expect(abs(drawnHeight(heights, gap: 5) - 250) < 0.001)
    }

    @Test func anEmptyCapsuleHasNoSegments() {
        #expect(ReviewCapsuleView.segmentHeights(values: [0, 0, 0, 0], barHeight: 40, gap: 1, minimumHeight: 3)
            == [0, 0, 0, 0])
    }
}
