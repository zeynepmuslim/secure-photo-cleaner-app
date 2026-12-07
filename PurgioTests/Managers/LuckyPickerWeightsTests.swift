//
//  LuckyPickerWeightsTests.swift
//  PurgioTests
//

import Foundation
import Testing
@testable import Purgio

@Suite("Lucky picker weights")
struct LuckyPickerWeightsTests {

    @Test func remainingUsesTheRecordOrTheBucket() {
        #expect(LuckyPickerWeights.remaining(total: 0, reviewed: 0, bucketCount: 42) == 42)
        #expect(LuckyPickerWeights.remaining(total: 10, reviewed: 4, bucketCount: 42) == 6)
        #expect(LuckyPickerWeights.remaining(total: 10, reviewed: 12, bucketCount: 42) == 0)
    }

    @Test func weightIsTheSquareRootOfWhatsLeft() {
        #expect(LuckyPickerWeights.weight(remaining: 16) == 4)
        #expect(LuckyPickerWeights.weight(remaining: 0) == 0)
    }

    @Test func filterWeightsAgainstTheMonth() {
        let month = 16   // √16 = 4
        #expect(LuckyPickerWeights.filterWeight(.none, isFinished: false, monthRemaining: month, subtypeLeft: 0) == 4)
        #expect(LuckyPickerWeights.filterWeight(.largeFiles, isFinished: false, monthRemaining: month, subtypeLeft: 0) == 2)
        #expect(abs(LuckyPickerWeights.filterWeight(.eyesClosed, isFinished: false, monthRemaining: month,
                                                    subtypeLeft: 0) - 1.4) < 1e-9)
    }

    @Test(arguments: [FilterContext.screenshots, .screenRecordings, .slowMotion, .timeLapse])
    func targetedFiltersUseTheirOwnCountWithABoost(context: FilterContext) {
        // √9 × 1.5, whatever the month holds.
        #expect(LuckyPickerWeights.filterWeight(context, isFinished: false, monthRemaining: 400, subtypeLeft: 9) == 4.5)
        #expect(LuckyPickerWeights.filterWeight(context, isFinished: false, monthRemaining: 400, subtypeLeft: 0) == 0)
        #expect(LuckyPickerWeights.filterWeight(context, isFinished: false, monthRemaining: 400, subtypeLeft: -3) == 0)
    }

    @Test(arguments: [FilterContext.none, .largeFiles, .eyesClosed, .screenshots, .screenRecordings,
                      .slowMotion, .timeLapse])
    func finishedFiltersNeverComeUp(context: FilterContext) {
        #expect(LuckyPickerWeights.filterWeight(context, isFinished: true, monthRemaining: 100, subtypeLeft: 50) == 0)
    }

    @Test func nothingToPickGivesNil() {
        var generator = SeededGenerator(seed: 1)
        let none: [(String, Double)] = []
        #expect(LuckyPickerWeights.weightedRandom(none, using: &generator) == nil)
        #expect(LuckyPickerWeights.weightedRandom([("a", 0.0), ("b", 0)], using: &generator) == nil)
    }

    @Test func zeroWeightsAreNeverPicked() {
        var generator = SeededGenerator(seed: 7)
        for _ in 0..<1_000 {
            let pick = LuckyPickerWeights.weightedRandom([("finished", 0.0), ("open", 1), ("empty", 0)],
                                                         using: &generator)
            #expect(pick == "open")
        }
    }

    @Test func picksFollowTheWeights() {
        var generator = SeededGenerator(seed: 42)
        var picks: [String: Int] = [:]
        for _ in 0..<10_000 {
            if let pick = LuckyPickerWeights.weightedRandom([("a", 1.0), ("b", 3)], using: &generator) {
                picks[pick, default: 0] += 1
            }
        }
        let shareOfB = Double(picks["b", default: 0]) / 10_000
        #expect(abs(shareOfB - 0.75) < 0.02)
    }

    @Test func sameSeedSamePicks() {
        var first = SeededGenerator(seed: 99)
        var second = SeededGenerator(seed: 99)
        let items = [("a", 1.0), ("b", 2), ("c", 3)]
        let a = (0..<20).map { _ in LuckyPickerWeights.weightedRandom(items, using: &first) }
        let b = (0..<20).map { _ in LuckyPickerWeights.weightedRandom(items, using: &second) }
        #expect(a == b)
    }
}
