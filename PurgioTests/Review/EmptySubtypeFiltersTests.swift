//
//  EmptySubtypeFiltersTests.swift
//  PurgioTests
//

import Foundation
import Testing
@testable import Purgio

@Suite("Empty subtype filters")
struct EmptySubtypeFiltersTests {

    private typealias FilterType = MonthFilterStatusStore.FilterType

    @Test func onlySubtypeFiltersWithZeroItemsAreEmpty() {
        let counts: [FilterType: Int] = [
            .slowMotion: 0,
            .timeLapse: 0,
            .screenRecordings: 2,
        ]
        #expect(FilterType.emptySubtypeFilters(counts: counts) == [.slowMotion, .timeLapse])
    }

    @Test func filtersWithoutASubtypeAreNeverEmpty() {
        let counts: [FilterType: Int] = [
            .allContent: 0,
            .largeFiles: 0,
            .eyesClosed: 0,
            .similar: 0,
            .screenshots: 0,
        ]
        #expect(FilterType.emptySubtypeFilters(counts: counts) == [.screenshots])
    }

    @Test func aFilterWithoutACountIsLeftAlone() {
        #expect(FilterType.emptySubtypeFilters(counts: [:]).isEmpty)
        #expect(FilterType.emptySubtypeFilters(counts: [.screenshots: 1]).isEmpty)
    }

    @Test func subtypesMatchTheDecksFilters() {
        #expect(FilterType.screenshots.mediaSubtype == .photoScreenshot)
        #expect(FilterType.screenRecordings.mediaSubtype == .videoScreenRecording)
        #expect(FilterType.slowMotion.mediaSubtype == .videoHighFrameRate)
        #expect(FilterType.timeLapse.mediaSubtype == .videoTimelapse)
        #expect(FilterType.largeFiles.mediaSubtype == nil)
    }
}
