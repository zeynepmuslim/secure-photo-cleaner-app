//
//  SegmentMinimumTests.swift
//  PurgioTests
//
//  A tiny non-zero share still shows: SegmentedBarView's 4pt and ReviewCapsuleView's 3pt minimums.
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

    @Test func aTinyCapsuleSegmentTakesThreePointsFromTheLargest() {
        // 40pt capsule, bottom-up delete / keep / store / left, 1pt gaps between visible segments
        let heights = ReviewCapsuleView.segmentHeights(
            values: [1, 0, 2, 97], barHeight: 40, gap: 1, minimumHeight: 3)
        #expect(heights[1] == 0)
        #expect(heights[0] == 3)
        #expect(heights[2] == 3)
        // Three visible segments: two gaps, so the heights add up to 38
        #expect(abs(heights.reduce(0, +) - 38) < 0.001)
    }

    @Test func anEmptyCapsuleHasNoSegments() {
        #expect(ReviewCapsuleView.segmentHeights(values: [0, 0, 0, 0], barHeight: 40, gap: 1, minimumHeight: 3)
            == [0, 0, 0, 0])
    }
}
