//
//  StorageAnalysisLogicTests.swift
//  PurgioTests
//

import Foundation
import Photos
import Testing
@testable import Purgio

@Suite("Storage analysis logic")
struct StorageAnalysisLogicTests {

    private let analyzed = Date(timeIntervalSince1970: 1_750_000_000)

    private func data(analyzed: Date, isPartial: Bool = false) -> StorageAnalysisData {
        StorageAnalysisData(photosCount: 10, photosBytes: 300, videosCount: 2, videosBytes: 200,
                            totalDeviceBytes: 2_000, availableBytes: 800, lastAnalysisDate: analyzed,
                            isPartial: isPartial)
    }

    private func later(_ seconds: TimeInterval) -> Date { analyzed.addingTimeInterval(seconds) }
    private func days(_ count: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: count, to: analyzed) ?? analyzed
    }

    @Test func usedAndOtherBytes() {
        let sample = data(analyzed: analyzed)
        #expect(sample.usedBytes == 1_200)
        #expect(sample.otherBytes == 700)
    }

    @Test func otherBytesNeverGoesNegative() {
        let sample = StorageAnalysisData(photosCount: 1, photosBytes: 900, videosCount: 1, videosBytes: 900,
                                         totalDeviceBytes: 1_000, availableBytes: 0, lastAnalysisDate: analyzed)
        #expect(sample.otherBytes == 0)
    }

    @Test func freshnessByWholeDays() {
        let sample = data(analyzed: analyzed)
        #expect(sample.freshness(at: analyzed) == .fresh)
        #expect(sample.freshness(at: later(23 * 3600)) == .fresh)
        #expect(sample.freshness(at: days(1)) == .recent)
        #expect(sample.freshness(at: days(6)) == .recent)
        #expect(sample.freshness(at: days(7)) == .stale)
        #expect(!sample.isStale(at: days(6)))
        #expect(sample.isStale(at: days(7)))
    }

    @Test func progressExpiresAfterAnHour() {
        var progress = StorageAnalysisProgress.fresh()
        progress.sessionDate = analyzed
        #expect(progress.isFresh(at: later(3_599)))
        #expect(!progress.isFresh(at: later(3_600)))
        #expect(progress.isResumable(at: later(60)))
        #expect(!progress.isResumable(at: later(3_600)))

        progress.isPhotosComplete = true
        progress.isVideosComplete = true
        #expect(!progress.isResumable(at: later(60)))
    }

    @Test func refreshDoesNothingBeforeAccessIsDecided() {
        #expect(StorageAnalysisManager.nextAction(authorization: .notDetermined, hasResumableProgress: true,
                                                  cachedData: nil, now: analyzed) == .none)
    }

    @Test func refreshResumesBeforeLookingAtTheCache() {
        #expect(StorageAnalysisManager.nextAction(authorization: .authorized, hasResumableProgress: true,
                                                  cachedData: data(analyzed: analyzed), now: analyzed) == .resume)
    }

    @Test(arguments: [PHAuthorizationStatus.authorized, .limited, .denied])
    func refreshStartsWithoutACache(authorization: PHAuthorizationStatus) {
        #expect(StorageAnalysisManager.nextAction(authorization: authorization, hasResumableProgress: false,
                                                  cachedData: nil, now: analyzed) == .start)
    }

    @Test func refreshStartsOverAPartialOrStaleCache() {
        #expect(StorageAnalysisManager.nextAction(authorization: .authorized, hasResumableProgress: false,
                                                  cachedData: data(analyzed: analyzed, isPartial: true),
                                                  now: analyzed) == .start)
        #expect(StorageAnalysisManager.nextAction(authorization: .authorized, hasResumableProgress: false,
                                                  cachedData: data(analyzed: analyzed), now: days(7)) == .start)
    }

    @Test func refreshKeepsAFreshCache() {
        #expect(StorageAnalysisManager.nextAction(authorization: .authorized, hasResumableProgress: false,
                                                  cachedData: data(analyzed: analyzed), now: days(6)) == .none)
    }
}
