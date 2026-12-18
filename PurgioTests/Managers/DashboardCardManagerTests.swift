//
//  DashboardCardManagerTests.swift
//  PurgioTests
//

import Foundation
import Photos
import Testing
@testable import Purgio

@Suite("Dashboard card manager")
struct DashboardCardManagerTests {

    private typealias Kind = DashboardCardManager.CardKind

    private func shares(hasResume: Bool, hasActivity: Bool, seed: UInt64, draws: Int = 20_000) -> [Kind: Double] {
        var generator = SeededGenerator(seed: seed)
        var counts: [Kind: Int] = [:]
        for _ in 0..<draws {
            let kind = DashboardCardManager.pickCardKind(hasResume: hasResume, hasActivity: hasActivity,
                                                         using: &generator)
            counts[kind, default: 0] += 1
        }
        return counts.mapValues { Double($0) / Double(draws) }
    }

    @Test func onlyMotivationWithoutProgressOrActivity() {
        #expect(shares(hasResume: false, hasActivity: false, seed: 1) == [.motivation: 1])
    }

    @Test func allThreeSplitSixtyTwentyFiveTwentyFive() {
        let result = shares(hasResume: true, hasActivity: true, seed: 2)
        #expect(abs(result[.motivation, default: 0] - 60.0 / 110) < 0.015)
        #expect(abs(result[.resume, default: 0] - 25.0 / 110) < 0.015)
        #expect(abs(result[.analytics, default: 0] - 25.0 / 110) < 0.015)
    }

    @Test func resumeOnlyWhileAMonthIsInProgress() {
        let result = shares(hasResume: false, hasActivity: true, seed: 3)
        #expect(result[.resume] == nil)
        #expect(abs(result[.analytics, default: 0] - 25.0 / 85) < 0.015)
    }

    @Test func sameSeedSameCards() {
        var first = SeededGenerator(seed: 5)
        var second = SeededGenerator(seed: 5)
        let a = (0..<30).map { _ in DashboardCardManager.pickCardKind(hasResume: true, hasActivity: true, using: &first) }
        let b = (0..<30).map { _ in DashboardCardManager.pickCardKind(hasResume: true, hasActivity: true, using: &second) }
        #expect(a == b)
    }

    @Test(arguments: [
        (deleted: 0, bytes: Int64(0), qualifies: false),
        (deleted: 19, bytes: Int64(50 * 1_048_576 - 1), qualifies: false),
        (deleted: 20, bytes: Int64(0), qualifies: true),
        (deleted: 0, bytes: Int64(50 * 1_048_576), qualifies: true),
    ])
    func analyticsNeedTwentyDeletionsOrFiftyMegabytes(deleted: Int, bytes: Int64, qualifies: Bool) {
        let data = DashboardCardManager.AnalyticsData(
            photosReviewed: 100, photosDeleted: deleted, videosReviewed: 0, videosDeleted: 0, totalSavedBytes: bytes)
        #expect(DashboardCardManager.qualifiesForAnalytics(data) == qualifies)
    }

    @Test func inProgressMonthsAreStartedUnfinishedPlainMonthsNewestFirst() {
        let directory = TemporaryDirectory()
        let testDefaults = TestDefaults()
        let progress = ReviewProgressStore(directory: directory.url)
        func save(_ key: String, _ media: PHAssetMediaType = .image, reviewed: Int, total: Int) {
            progress.save(ReviewCounts(currentIndex: reviewed, reviewed: reviewed, deleted: 0, kept: reviewed,
                                       stored: 0, total: total), forMonthKey: key, mediaType: media)
        }
        save("2025-03", reviewed: 4, total: 10)
        save("2025-08", .video, reviewed: 1, total: 3)
        save("2025-05", reviewed: 0, total: 10)          // not started
        save("2025-06", reviewed: 10, total: 10)         // complete
        save("2025-07", reviewed: 2, total: 0)           // no total
        save("year-2019", reviewed: 3, total: 20)        // year session
        save("2025-03_similar", reviewed: 1, total: 4)   // filter key

        let manager = DashboardCardManager(defaults: testDefaults.defaults, progressStore: progress)
        let months = manager.getInProgressMonths()

        #expect(months.map(\.monthKey) == ["2025-08", "2025-03"])
        #expect(months.map(\.mediaType) == [.video, .image])
        #expect(months.last?.percentComplete == 40)
    }

    @Test func newestInProgressIncludesASparseYearByDate() {
        let directory = TemporaryDirectory()
        let testDefaults = TestDefaults()
        let progress = ReviewProgressStore(directory: directory.url)
        func save(_ key: String, _ media: PHAssetMediaType = .image, reviewed: Int, total: Int) {
            progress.save(ReviewCounts(currentIndex: reviewed, reviewed: reviewed, deleted: 0, kept: reviewed,
                                       stored: 0, total: total), forMonthKey: key, mediaType: media)
        }
        save("2011-04", reviewed: 1, total: 60)
        save("year-2012", reviewed: 3, total: 20)
        save("2012-12", .video, reviewed: 1, total: 4)
        save("year-2018", .video, reviewed: 20, total: 20)   // complete

        let manager = DashboardCardManager(defaults: testDefaults.defaults, progressStore: progress)

        // Photos: the 2012 year session sorts after 2011's month
        #expect(manager.newestInProgressMonth(mediaType: .image)?.monthKey == "year-2012")
        #expect(manager.newestInProgressMonth(mediaType: .video)?.monthKey == "2012-12")
        // The random resume card still reads plain months only
        #expect(!manager.getInProgressMonths().contains { $0.monthKey.hasPrefix("year-") })
    }
}
