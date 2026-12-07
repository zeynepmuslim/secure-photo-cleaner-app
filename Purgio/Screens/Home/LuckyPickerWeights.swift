//
//  LuckyPickerWeights.swift
//  Purgio
//
//  Created by ZeynepMüslim on 24.11.2026.
//

import Foundation

/// The Lucky wheel's weighted pick: how likely each media type, month and filter is, against
/// `√items left`. The targeted filters (Screenshots, Screen Recordings, Slow Motion, Time-lapse)
/// have a real count and get a boost; Largest First and Eyes Closed can't be counted without a
/// scan, so they take a fixed share of the month. A weight of 0 never comes up.
enum LuckyPickerWeights {

    static let targetedBoost: Double = 1.5
    static let largestShare: Double = 0.5
    static let eyesClosedShare: Double = 0.35

    /// Items still to review in a month: its record's total minus what's reviewed, or the bucket's
    /// count before it has a record.
    static func remaining(total: Int, reviewed: Int, bucketCount: Int) -> Int {
        guard total > 0 else { return bucketCount }
        return max(0, total - reviewed)
    }

    /// A month's (or a media type's, summed over its unfinished months) weight.
    static func weight(remaining: Int) -> Double {
        Double(max(0, remaining)).squareRoot()
    }

    /// A filter's weight in a month. `subtypeLeft` is the subtype's count in the month minus the
    /// filter key's reviewed count; only the targeted filters read it.
    static func filterWeight(_ context: FilterContext, isFinished: Bool, monthRemaining: Int,
                             subtypeLeft: Int) -> Double {
        guard !isFinished else { return 0 }
        let monthWeight = weight(remaining: monthRemaining)
        switch context {
        case .none:
            return monthWeight
        case .largeFiles:
            return monthWeight * largestShare
        case .eyesClosed:
            return monthWeight * eyesClosedShare
        case .screenshots, .screenRecordings, .slowMotion, .timeLapse:
            return subtypeLeft > 0 ? Double(subtypeLeft).squareRoot() * targetedBoost : 0
        }
    }

    /// One of `items`, each as likely as its weight; nil when none weighs anything (Go is then
    /// disabled).
    static func weightedRandom<T, G: RandomNumberGenerator>(_ items: [(T, Double)],
                                                            using generator: inout G) -> T? {
        let total = items.reduce(0) { $0 + max(0, $1.1) }
        guard total > 0 else { return nil }
        var target = Double.random(in: 0..<total, using: &generator)
        for (item, weight) in items where weight > 0 {
            if target < weight { return item }
            target -= weight
        }
        return items.last { $0.1 > 0 }?.0
    }
}
