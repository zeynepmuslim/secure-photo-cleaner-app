//
//  FoldRegionTests.swift
//  PurgioTests
//
//  The iPhone Duo fold as pure geometry: which reserved region counts, the one-third rule and the pose.
//

import UIKit
import Testing
@testable import Purgio

@Suite("Fold region")
struct FoldRegionTests {

    /// The inner display held sideways (951×669) with its vertical fold band.
    private let sideways = CGRect(x: 0, y: 0, width: 951, height: 669)
    private let verticalFold = CGRect(x: 463, y: 0, width: 25, height: 669)
    /// The inner display upright (669×951) with its horizontal fold band.
    private let upright = CGRect(x: 0, y: 0, width: 669, height: 951)
    private let horizontalFold = CGRect(x: 0, y: 463, width: 669, height: 25)

    private func region(_ frame: CGRect, active: Bool) -> FoldRegion.Candidate {
        FoldRegion.Candidate(frame: frame, isActive: active)
    }

    // MARK: - Active and inactive

    @Test func anActiveFoldIsTheActiveFold() {
        let candidates = [region(verticalFold, active: true)]
        #expect(FoldRegion.activeFold(from: candidates, bounds: sideways) == verticalFold)
        #expect(FoldRegion.splittingFold(from: candidates, bounds: sideways) == verticalFold)
    }

    @Test func fullyOpenHasNoActiveFoldButStillSplits() {
        let candidates = [region(verticalFold, active: false)]
        #expect(FoldRegion.activeFold(from: candidates, bounds: sideways) == nil)
        #expect(FoldRegion.splittingFold(from: candidates, bounds: sideways) == verticalFold)
    }

    @Test func noRegionsMeansNoFold() {
        #expect(FoldRegion.activeFold(from: [], bounds: sideways) == nil)
        #expect(FoldRegion.splittingFold(from: [], bounds: sideways) == nil)
    }

    @Test func aFoldOutsideTheViewDoesntCount() {
        let outside = CGRect(x: 1_200, y: 0, width: 25, height: 669)
        #expect(FoldRegion.activeFold(from: [region(outside, active: true)], bounds: sideways) == nil)
        #expect(FoldRegion.splittingFold(from: [region(outside, active: true)], bounds: sideways) == nil)
    }

    @Test func theFirstActiveRegionWins() {
        let other = CGRect(x: 300, y: 0, width: 20, height: 669)
        let candidates = [region(other, active: false), region(verticalFold, active: true)]
        #expect(FoldRegion.activeFold(from: candidates, bounds: sideways) == verticalFold)
        #expect(FoldRegion.fold(from: candidates, bounds: sideways, includeInactive: true) == other)
    }

    // MARK: - One-third rule

    @Test func bothDuoBandsSplitTheInnerDisplay() {
        #expect(FoldRegion.splittingFold(fold: verticalFold, bounds: sideways) == verticalFold)
        #expect(FoldRegion.splittingFold(fold: horizontalFold, bounds: upright) == horizontalFold)
    }

    @Test(arguments: [
        (center: 299.5, splits: false),   // under a third of 900
        (center: 300.5, splits: true),
        (center: 450.0, splits: true),
        (center: 600.0, splits: true),    // exactly two thirds
        (center: 600.5, splits: false),
    ])
    func aFoldSplitsOnlyWithAThirdOnEachSide(center: Double, splits: Bool) {
        let bounds = CGRect(x: 0, y: 0, width: 900, height: 600)
        let fold = CGRect(x: center - 10, y: 0, width: 20, height: 600)
        #expect((FoldRegion.splittingFold(fold: fold, bounds: bounds) != nil) == splits)
    }

    @Test func theExactThirdSplits() {
        let bounds = CGRect(x: 0, y: 0, width: 900, height: 600)
        let fold = CGRect(x: 290, y: 0, width: 20, height: 600)   // center 300 = 900 / 3
        #expect(FoldRegion.splittingFold(fold: fold, bounds: bounds) == fold)
    }

    @Test func splitViewAtTheFoldDoesntSplit() {
        // The app fills the left half: the fold only overlaps its trailing edge
        let leftHalf = CGRect(x: 0, y: 0, width: 470, height: 669)
        let edgeFold = CGRect(x: 463, y: 0, width: 25, height: 669)
        #expect(FoldRegion.splittingFold(from: [region(edgeFold, active: false)], bounds: leftHalf) == nil)
        // It's still the active fold while folded: controls clear it, columns don't split
        #expect(FoldRegion.activeFold(from: [region(edgeFold, active: true)], bounds: leftHalf) == edgeFold)
    }

    @Test func aHorizontalFoldUsesTheHeight() {
        let fold = CGRect(x: 0, y: 100, width: 669, height: 25)   // center 112.5, under 951 / 3
        #expect(FoldRegion.splittingFold(fold: fold, bounds: upright) == nil)
    }

    // MARK: - Pose

    @Test func poseFollowsTheBandsShape() {
        #expect(FoldRegion.pose(for: nil) == .flat)
        #expect(FoldRegion.pose(for: .zero) == .flat)
        #expect(FoldRegion.pose(for: verticalFold) == .book)
        #expect(FoldRegion.pose(for: horizontalFold) == .table)
    }
}
