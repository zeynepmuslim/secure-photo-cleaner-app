//
//  SwipeDecisionTests.swift
//  PurgioTests
//

import CoreGraphics
import Testing
@testable import Purgio

@Suite("Swipe decision")
struct SwipeDecisionTests {

    private static func decide(_ tx: CGFloat, _ ty: CGFloat, _ vx: CGFloat = 0, _ vy: CGFloat = 0) -> SwipeDecision {
        SwipeDecision.resolve(translation: CGPoint(x: tx, y: ty), velocity: CGPoint(x: vx, y: vy))
    }

    @Test func smallDragSpringsBack() {
        #expect(Self.decide(0, 0) == .springBack)
        #expect(Self.decide(60, 20) == .springBack)
        #expect(Self.decide(-99, 0) == .springBack)
    }

    @Test func distanceThresholdIsExclusive() {
        #expect(Self.decide(100, 0) == .springBack)
        #expect(Self.decide(101, 0) == .keep)
        #expect(Self.decide(-101, 0) == .delete)
    }

    @Test func fastFlickCompletesAShortDrag() {
        #expect(Self.decide(40, 0, 801, 0) == .keep)
        #expect(Self.decide(-40, 0, -801, 0) == .delete)
        #expect(Self.decide(40, 0, 800, 0) == .springBack)
    }

    @Test func directionComesFromVelocityInsideTheDeadZone() {
        #expect(Self.decide(5, 0, -900, 0) == .delete)
        #expect(Self.decide(-5, 0, 900, 0) == .keep)
        // Past 10pt the drag itself decides, even against the velocity.
        #expect(Self.decide(11, 0, -900, 0) == .keep)
    }

    @Test func steepUpDragStores() {
        #expect(Self.decide(0, -101) == .store)
        #expect(Self.decide(30, -120) == .store)
        #expect(Self.decide(0, -100) == .springBack)
    }

    @Test func fastSteepUpFlickStores() {
        #expect(Self.decide(0, -20, 0, -801) == .store)
        #expect(Self.decide(0, -20, 100, -900) == .store)
    }

    @Test func rightwardArcIsNotUp() {
        // 51° from horizontal: a thumb arcing up and to the right is a keep, not a store.
        #expect(Self.decide(120, -150) == .keep)
        #expect(Self.decide(-120, -150) == .delete)
        // A shallow up flick that isn't fast enough sideways springs back.
        #expect(Self.decide(0, -20, 600, -900) == .springBack)
    }

    @Test func downwardDragNeverStores() {
        #expect(Self.decide(0, 300, 0, 2_000) == .springBack)
    }
}
