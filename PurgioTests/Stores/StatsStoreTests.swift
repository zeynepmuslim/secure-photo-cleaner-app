//
//  StatsStoreTests.swift
//  PurgioTests
//

import Foundation
import Photos
import Testing
@testable import Purgio

@Suite("Stats store")
struct StatsStoreTests {

    @Test func recordsPerMediaType() {
        let directory = TemporaryDirectory()
        let store = StatsStore(directory: directory.url)
        store.recordReview(for: .image)
        store.recordReview(for: .image)
        store.recordReview(for: .video)
        store.recordReview(for: .audio)
        store.recordDeletion(for: .image, bytes: 1_000)
        store.recordDeletion(for: .video, bytes: 5_000)

        #expect(store.photosReviewed == 2)
        #expect(store.videosReviewed == 1)
        #expect(store.totalReviewed == 3)
        #expect(store.photosDeleted == 1)
        #expect(store.videosDeleted == 1)
        #expect(store.totalDeleted == 2)
        #expect(store.spaceSavedBytes == 6_000)
    }

    @Test func undoReversesAndNeverGoesBelowZero() {
        let directory = TemporaryDirectory()
        let store = StatsStore(directory: directory.url)
        store.recordDeletion(for: .image, bytes: 100)
        store.undoDeletion(for: .image, bytes: 100)
        store.undoDeletion(for: .image, bytes: 100)
        store.undoReview(for: .video)

        #expect(store.photosDeleted == 0)
        #expect(store.spaceSavedBytes == 0)
        #expect(store.videosReviewed == 0)
    }

    @Test func settersClampAtZero() {
        let directory = TemporaryDirectory()
        let store = StatsStore(directory: directory.url)
        store.photosReviewed = -5
        #expect(store.photosReviewed == 0)
    }

    @Test func resetAllZeroesEverything() {
        let directory = TemporaryDirectory()
        let store = StatsStore(directory: directory.url)
        store.recordReview(for: .image)
        store.recordDeletion(for: .video, bytes: 42)
        store.resetAll()
        #expect(store.totalReviewed == 0)
        #expect(store.totalDeleted == 0)
        #expect(store.spaceSavedBytes == 0)
    }

    @Test func concurrentRecordsAndUndosAddUpExactly() {
        let directory = TemporaryDirectory()
        let store = StatsStore(directory: directory.url)

        DispatchQueue.concurrentPerform(iterations: 1_000) { index in
            let mediaType: PHAssetMediaType = index.isMultiple(of: 2) ? .image : .video
            store.recordReview(for: mediaType)
            store.recordDeletion(for: mediaType, bytes: 10)
        }
        DispatchQueue.concurrentPerform(iterations: 500) { index in
            let mediaType: PHAssetMediaType = index.isMultiple(of: 2) ? .image : .video
            store.undoReview(for: mediaType)
            store.undoDeletion(for: mediaType, bytes: 10)
        }

        #expect(store.photosReviewed == 250)
        #expect(store.videosReviewed == 250)
        #expect(store.photosDeleted == 250)
        #expect(store.videosDeleted == 250)
        #expect(store.spaceSavedBytes == 5_000)

        store.flush()
        let reloaded = StatsStore(directory: directory.url)
        #expect(reloaded.totalReviewed == 500)
        #expect(reloaded.spaceSavedBytes == 5_000)
    }

    @Test func statsSurviveAFreshInstance() {
        let directory = TemporaryDirectory()
        let store = StatsStore(directory: directory.url)
        store.recordReview(for: .video)
        store.recordDeletion(for: .video, bytes: 2_048)
        store.flush()

        let reloaded = StatsStore(directory: directory.url)
        #expect(reloaded.videosReviewed == 1)
        #expect(reloaded.videosDeleted == 1)
        #expect(reloaded.spaceSavedBytes == 2_048)
    }

    @Test func corruptFileLoadsZeros() throws {
        let directory = TemporaryDirectory()
        try Data("{\"photosReviewed\": \"lots\"}".utf8).write(to: directory.file("stats.json"))
        let store = StatsStore(directory: directory.url)
        #expect(store.totalReviewed == 0)
    }
}
