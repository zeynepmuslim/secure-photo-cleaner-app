//
//  MonthFilterStatusStoreTests.swift
//  PurgioTests
//

import Foundation
import Photos
import Testing
@testable import Purgio

@MainActor
@Suite("Month filter status store")
struct MonthFilterStatusStoreTests {

    @Test func markAndUnmarkAFilter() {
        let directory = TemporaryDirectory()
        let store = MonthFilterStatusStore(directory: directory.url)
        #expect(!store.isFilterFinished(monthKey: "2025-08", filter: .screenshots))

        store.markFilterFinished(monthKey: "2025-08", filter: .screenshots)
        store.markFilterFinished(monthKey: "2025-08", filter: .screenshots)
        #expect(store.isFilterFinished(monthKey: "2025-08", filter: .screenshots))
        #expect(store.getFinishedFiltersCount(monthKey: "2025-08") == 1)
        #expect(!store.isFilterFinished(monthKey: "2025-07", filter: .screenshots))

        store.markFilterNotFinished(monthKey: "2025-08", filter: .screenshots)
        #expect(!store.isFilterFinished(monthKey: "2025-08", filter: .screenshots))
        #expect(store.getFinishedFiltersCount(monthKey: "2025-08") == 0)
    }

    @Test func clearAllFinishedFiltersClearsOneMonth() {
        let directory = TemporaryDirectory()
        let store = MonthFilterStatusStore(directory: directory.url)
        store.markFilterFinished(monthKey: "2025-08", filter: .similar)
        store.markFilterFinished(monthKey: "2025-08", filter: .largeFiles)
        store.markFilterFinished(monthKey: "2025-07", filter: .similar)

        store.clearAllFinishedFilters(monthKey: "2025-08")
        #expect(store.getFinishedFiltersCount(monthKey: "2025-08") == 0)
        #expect(store.isFilterFinished(monthKey: "2025-07", filter: .similar))
    }

    @Test(arguments: [PHAssetMediaType.image, .video])
    func allFiltersFinishedNeedsEveryFilterOfTheMediaType(mediaType: PHAssetMediaType) {
        let directory = TemporaryDirectory()
        let store = MonthFilterStatusStore(directory: directory.url)
        let filters = MonthFilterStatusStore.filters(for: mediaType)
        for filter in filters.dropLast() {
            store.markFilterFinished(monthKey: "2025-08", filter: filter)
        }
        #expect(!store.areAllFiltersFinished(monthKey: "2025-08", mediaType: mediaType))
        store.markFilterFinished(monthKey: "2025-08", filter: filters[filters.count - 1])
        #expect(store.areAllFiltersFinished(monthKey: "2025-08", mediaType: mediaType))
    }

    @Test func filtersPerMediaType() {
        #expect(MonthFilterStatusStore.filters(for: .image) ==
            [.allContent, .screenshots, .largeFiles, .eyesClosed, .similar])
        #expect(MonthFilterStatusStore.filters(for: .video) ==
            [.allContent, .largeFiles, .screenRecordings, .slowMotion, .timeLapse])
    }

    @Test func filterRawValuesAreTheProgressSubKeys() {
        #expect(MonthFilterStatusStore.FilterType.allCases.map(\.rawValue) == [
            "allContent", "screenshots", "largeFiles", "eyesClosed",
            "similar", "screenRecordings", "slowMotion", "timeLapse",
        ])
    }

    @Test func flagsSurviveAFreshInstance() {
        let directory = TemporaryDirectory()
        let store = MonthFilterStatusStore(directory: directory.url)
        store.markFilterFinished(monthKey: "2025-08", filter: .eyesClosed)
        store.markFilterFinished(monthKey: "year-2019", filter: .similar)
        store.flush()

        let reloaded = MonthFilterStatusStore(directory: directory.url)
        #expect(reloaded.isFilterFinished(monthKey: "2025-08", filter: .eyesClosed))
        #expect(reloaded.isFilterFinished(monthKey: "year-2019", filter: .similar))
        #expect(!reloaded.isFilterFinished(monthKey: "2025-08", filter: .similar))
    }

    @Test func corruptFileLoadsEmpty() throws {
        let directory = TemporaryDirectory()
        try Data("[1, 2".utf8).write(to: directory.file("monthFilterStatus.json"))
        let store = MonthFilterStatusStore(directory: directory.url)
        #expect(store.getFinishedFiltersCount(monthKey: "2025-08") == 0)
    }
}
