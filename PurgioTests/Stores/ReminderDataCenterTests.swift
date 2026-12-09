//
//  ReminderDataCenterTests.swift
//  PurgioTests
//

import Foundation
import Photos
import Testing
@testable import Purgio

@MainActor
@Suite("Reminder data center")
struct ReminderDataCenterTests {

    @Test func startsWithDefaults() {
        let directory = TemporaryDirectory()
        let center = ReminderDataCenter(directory: directory.url)
        #expect(center.lastCleanDate == nil)
        #expect(center.lastCleanedCount == 0)
        #expect(center.reminderOpenCount == 0)
        #expect(center.reviewProgressByMonth.isEmpty)
    }

    @Test func markCleanedNowRecordsTheClean() throws {
        let directory = TemporaryDirectory()
        let center = ReminderDataCenter(directory: directory.url)
        let before = Date()
        center.markCleanedNow(count: 12, cleanedBytes: 3_000, potentialSavingsBytes: 9_000, savedBytes: 4_000)

        let cleaned = try #require(center.lastCleanDate)
        #expect(cleaned >= before)
        #expect(center.lastCleanedCount == 12)
        #expect(center.lastCleanedBytes == 3_000)
        #expect(center.lastPotentialSavingsBytes == 9_000)
        #expect(center.lastStorageSavedBytes == 4_000)
    }

    @Test func reminderOpenCountCountsUpAndClampsAtZero() {
        let directory = TemporaryDirectory()
        let center = ReminderDataCenter(directory: directory.url)
        center.recordReminderOpened()
        center.recordReminderOpened()
        #expect(center.reminderOpenCount == 2)
        center.reminderOpenCount = -3
        #expect(center.reminderOpenCount == 0)
    }

    @Test func valuesSurviveAFreshInstance() {
        let directory = TemporaryDirectory()
        let center = ReminderDataCenter(directory: directory.url)
        let date = Date(timeIntervalSince1970: 1_750_000_000)
        center.lastReviewDate = date
        center.lastReviewMonthKey = "2025-08"
        center.lastSimilarReviewDate = date
        center.reviewProgressByMonth = ["2025-08": 0.5, "2025-07": 1.0]
        center.markCleanedNow(count: 4, cleanedBytes: 800)
        center.recordReminderOpened()
        center.flush()

        let reloaded = ReminderDataCenter(directory: directory.url)
        #expect(reloaded.lastReviewDate == date)
        #expect(reloaded.lastReviewMonthKey == "2025-08")
        #expect(reloaded.lastSimilarReviewDate == date)
        #expect(reloaded.reviewProgressByMonth == ["2025-08": 0.5, "2025-07": 1.0])
        #expect(reloaded.lastCleanedCount == 4)
        #expect(reloaded.lastCleanedBytes == 800)
        #expect(reloaded.reminderOpenCount == 1)
    }

    @Test func corruptFileLoadsDefaults() throws {
        let directory = TemporaryDirectory()
        try Data("{".utf8).write(to: directory.file("reminderData.json"))
        let center = ReminderDataCenter(directory: directory.url)
        #expect(center.lastCleanDate == nil)
        #expect(center.lastCleanedCount == 0)
    }
}
