//
//  ReviewProgressStoreTests.swift
//  PurgioTests
//

import Foundation
import Photos
import Testing
@testable import Purgio

@Suite("Review progress store")
struct ReviewProgressStoreTests {

    @Test func unknownKeyReadsAllZeros() {
        let directory = TemporaryDirectory()
        let store = ReviewProgressStore(directory: directory.url)
        let progress = store.getProgress(forMonthKey: "2025-08")
        #expect(progress == (0, 0, 0, 0, 0, 0))
    }

    @Test func saveThenGet() {
        let directory = TemporaryDirectory()
        let store = ReviewProgressStore(directory: directory.url)
        store.saveProgress(forMonthKey: "2025-08", currentIndex: 7, reviewedCount: 6,
                           deletedCount: 3, keptCount: 2, storedCount: 1, originalTotalCount: 40)
        let progress = store.getProgress(forMonthKey: "2025-08")
        #expect(progress == (7, 6, 3, 2, 1, 40))
    }

    @Test func photoAndVideoKeysAreSeparate() {
        let directory = TemporaryDirectory()
        let store = ReviewProgressStore(directory: directory.url)
        store.saveProgress(forMonthKey: "2025-08", mediaType: .image, currentIndex: 1, reviewedCount: 1,
                           deletedCount: 1, keptCount: 0, storedCount: 0, originalTotalCount: 10)
        store.saveProgress(forMonthKey: "2025-08", mediaType: .video, currentIndex: 2, reviewedCount: 2,
                           deletedCount: 0, keptCount: 2, storedCount: 0, originalTotalCount: 5)
        #expect(store.getProgress(forMonthKey: "2025-08", mediaType: .image).originalTotalCount == 10)
        #expect(store.getProgress(forMonthKey: "2025-08", mediaType: .video).originalTotalCount == 5)
        #expect(Set(store.getAllProgress().keys) == ["photo_2025-08", "video_2025-08"])
    }

    @Test func batchSaveWritesEveryKey() {
        let directory = TemporaryDirectory()
        let store = ReviewProgressStore(directory: directory.url)
        store.batchSave([
            (monthKey: "2025-08_similar", mediaType: .image, currentIndex: 4, reviewedCount: 4,
             deletedCount: 3, keptCount: 1, storedCount: 0, originalTotalCount: 4),
            (monthKey: "2025-08", mediaType: .image, currentIndex: 0, reviewedCount: 10,
             deletedCount: 6, keptCount: 3, storedCount: 1, originalTotalCount: 50),
        ])
        #expect(store.getProgress(forMonthKey: "2025-08_similar") == (4, 4, 3, 1, 0, 4))
        #expect(store.getProgress(forMonthKey: "2025-08") == (0, 10, 6, 3, 1, 50))
        #expect(store.getAllProgress().count == 2)
    }

    @Test(arguments: [
        (reviewed: 0, total: 0, complete: false),
        (reviewed: 5, total: 0, complete: false),
        (reviewed: 9, total: 10, complete: false),
        (reviewed: 10, total: 10, complete: true),
        (reviewed: 12, total: 10, complete: true),
    ])
    func completeNeedsAKnownTotalFullyReviewed(reviewed: Int, total: Int, complete: Bool) {
        let directory = TemporaryDirectory()
        let store = ReviewProgressStore(directory: directory.url)
        store.saveProgress(forMonthKey: "2025-08", currentIndex: reviewed, reviewedCount: reviewed,
                           deletedCount: 0, keptCount: reviewed, storedCount: 0, originalTotalCount: total)
        #expect(store.isComplete(monthKey: "2025-08") == complete)
    }

    @Test func markCompleteReviewsEverything() {
        let directory = TemporaryDirectory()
        let store = ReviewProgressStore(directory: directory.url)
        store.markComplete(forMonthKey: "2025-08", totalCount: 20, deletedCount: 5, keptCount: 14,
                           storedCount: 1, originalTotalCount: 20)
        #expect(store.getProgress(forMonthKey: "2025-08") == (20, 20, 5, 14, 1, 20))
        #expect(store.isComplete(monthKey: "2025-08"))
    }

    @Test func resetProgressZeroesTheRecord() {
        let directory = TemporaryDirectory()
        let store = ReviewProgressStore(directory: directory.url)
        store.markComplete(forMonthKey: "2025-08", totalCount: 20, deletedCount: 5, keptCount: 15,
                           storedCount: 0, originalTotalCount: 20)
        store.resetProgress(forMonthKey: "2025-08")
        #expect(store.getProgress(forMonthKey: "2025-08") == (0, 0, 0, 0, 0, 0))
        #expect(!store.isComplete(monthKey: "2025-08"))
    }

    @Test func progressSurvivesAFreshInstance() {
        let directory = TemporaryDirectory()
        let store = ReviewProgressStore(directory: directory.url)
        store.saveProgress(forMonthKey: "year-2019", mediaType: .video, currentIndex: 3, reviewedCount: 3,
                           deletedCount: 1, keptCount: 1, storedCount: 1, originalTotalCount: 30)
        store.flush()

        let reloaded = ReviewProgressStore(directory: directory.url)
        #expect(reloaded.getProgress(forMonthKey: "year-2019", mediaType: .video) == (3, 3, 1, 1, 1, 30))
    }

    @Test func corruptFileLoadsEmpty() throws {
        let directory = TemporaryDirectory()
        try Data("garbage".utf8).write(to: directory.file("reviewProgress.json"))
        let store = ReviewProgressStore(directory: directory.url)
        #expect(store.getAllProgress().isEmpty)
    }
}
