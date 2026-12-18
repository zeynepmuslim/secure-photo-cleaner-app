//
//  LuckyPickerMonthOptionsTests.swift
//  PurgioTests
//

import Foundation
import Testing
@testable import Purgio

@Suite("Lucky picker month options")
struct LuckyPickerMonthOptionsTests {

    private typealias Bucket = PhotoLibraryService.MonthBucket

    @Test func sparseYearIsOneOptionAndBigYearsKeepTheirMonths() {
        let buckets = [
            Bucket(key: "2025-08", title: "August 2025", totalCount: 40),
            Bucket(key: "2025-07", title: "July 2025", totalCount: 30),
            Bucket(key: "2018-03", title: "March 2018", totalCount: 5),
            Bucket(key: "2011-05", title: "May 2011", totalCount: 12),
            Bucket(key: "2009-10", title: "October 2009", totalCount: 3),
            Bucket(key: "2009-02", title: "February 2009", totalCount: 4),
        ]
        let options = LuckyPickerSheetViewController.monthOptions(from: buckets)

        #expect(options.map(\.key) == ["2025-08", "2025-07", "year-2018", "year-2011", "year-2009"])
        #expect(options.map(\.title) == ["August 2025", "July 2025", "2018", "2011", "2009"])
        #expect(options.map(\.totalCount) == [40, 30, 5, 12, 7])
    }

    @Test func aYearAtTheThresholdStaysMonthByMonth() {
        let threshold = GeneralConstants.BulkYear.sparseYearThreshold
        let buckets = [
            Bucket(key: "2020-02", title: "February 2020", totalCount: threshold - 1),
            Bucket(key: "2020-01", title: "January 2020", totalCount: 1),
        ]
        let options = LuckyPickerSheetViewController.monthOptions(from: buckets)
        #expect(options.map(\.key) == ["2020-02", "2020-01"])
    }
}

@Suite("Lucky picker media column")
struct LuckyPickerPickableMediaTests {

    @Test func bothMediaTypesWithMonthsLeftAreOffered() {
        #expect(LuckyPickerSheetViewController.pickableMedia(photosLeft: true, videosLeft: true) == [.photos, .videos])
    }

    @Test func aMediaTypeWithNoMonthsLeftIsLeftOut() {
        #expect(LuckyPickerSheetViewController.pickableMedia(photosLeft: true, videosLeft: false) == [.photos])
        #expect(LuckyPickerSheetViewController.pickableMedia(photosLeft: false, videosLeft: true) == [.videos])
    }

    @Test func nothingLeftOffersNothing() {
        #expect(LuckyPickerSheetViewController.pickableMedia(photosLeft: false, videosLeft: false).isEmpty)
    }
}
