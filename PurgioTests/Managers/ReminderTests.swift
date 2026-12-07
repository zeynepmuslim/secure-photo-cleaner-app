//
//  ReminderTests.swift
//  PurgioTests
//
//  The reminder's trigger (request id, time) and the signals that pick its text.
//

import Foundation
import Photos
import Testing
@testable import Purgio

@Suite("Reminder trigger")
struct ReminderTriggerTests {

    private typealias Service = ReminderNotificationService

    private func schedule(_ frequency: ReminderFrequency, hour: Int = 20, monthDay: Int = 1) -> Service.ReminderSchedule {
        Service.ReminderSchedule(hour: hour, minute: 0, frequency: frequency, weekdays: [6], monthDay: monthDay)
    }

    @Test func dailyRepeatsAtTheHourOnARandomMinute() {
        var generator = SeededGenerator(seed: 1)
        let trigger = Service.trigger(for: schedule(.daily, hour: 9), using: &generator)
        #expect(trigger.requestId == "cleanupReminder.daily")
        #expect(trigger.dateComponents.hour == 9)
        #expect((0...59).contains(trigger.dateComponents.minute ?? -1))
        #expect(trigger.dateComponents.weekday == nil)
        #expect(trigger.dateComponents.day == nil)
    }

    @Test func weeklyNamesItsWeekdayInTheId() throws {
        var generator = SeededGenerator(seed: 2)
        for _ in 0..<50 {
            let trigger = Service.trigger(for: schedule(.weekly), using: &generator)
            let weekday = try #require(trigger.dateComponents.weekday)
            #expect((1...7).contains(weekday))
            #expect(trigger.requestId == "cleanupReminder.weekly_\(weekday)")
            #expect(trigger.dateComponents.day == nil)
        }
    }

    @Test func monthlyUsesTheMonthDay() {
        var generator = SeededGenerator(seed: 3)
        let trigger = Service.trigger(for: schedule(.monthly, monthDay: 15), using: &generator)
        #expect(trigger.requestId == "cleanupReminder.monthly")
        #expect(trigger.dateComponents.day == 15)
        #expect(trigger.dateComponents.hour == 20)
        #expect(trigger.dateComponents.weekday == nil)
    }

    @Test func sameSeedSameTrigger() {
        var first = SeededGenerator(seed: 11)
        var second = SeededGenerator(seed: 11)
        #expect(Service.trigger(for: schedule(.weekly), using: &first) ==
            Service.trigger(for: schedule(.weekly), using: &second))
    }

    @Test func minutesSpreadOverTheHour() {
        var generator = SeededGenerator(seed: 4)
        let minutes = Set((0..<300).compactMap { _ in
            Service.trigger(for: schedule(.daily), using: &generator).dateComponents.minute
        })
        #expect(minutes.allSatisfy { (0...59).contains($0) })
        #expect(minutes.count > 40)
    }
}

@MainActor
@Suite("Reminder signals")
struct ReminderSignalTests {

    private let fallback = [ReminderEntry(title: "fallback", body: "body")]

    private func title(_ signal: String) -> String {
        NSLocalizedString("notification.title.\(signal)", comment: "")
    }

    private func day(_ offset: Int, from date: Date) -> Date {
        Calendar.current.date(byAdding: .day, value: offset, to: date) ?? date
    }

    private struct Fixture {
        let directory = TemporaryDirectory()
        let statsDirectory = TemporaryDirectory()
        let center: ReminderDataCenter
        let stats: StatsStore

        init() {
            center = ReminderDataCenter(directory: directory.url)
            stats = StatsStore(directory: statsDirectory.url)
        }
    }

    private func titles(_ fixture: Fixture, now: Date, binCount: Int = 0) -> Set<String> {
        Set(fixture.center.notificationMessages(fallback: fallback, now: now, binCount: binCount,
                                                stats: fixture.stats).map(\.title))
    }

    @Test func noActivityGivesTheFallback() {
        let fixture = Fixture()
        let messages = fixture.center.notificationMessages(fallback: fallback, now: Date(), binCount: 0,
                                                           stats: fixture.stats)
        #expect(messages.map(\.title) == ["fallback"])
    }

    @Test func aMonthSinceTheLastClean() {
        let fixture = Fixture()
        let cleaned = Date(timeIntervalSince1970: 1_750_000_000)
        fixture.center.markCleanedNow(count: 0, now: cleaned)
        #expect(!titles(fixture, now: day(29, from: cleaned)).contains(title("monthSinceCleanup")))
        #expect(titles(fixture, now: day(30, from: cleaned)).contains(title("monthSinceCleanup")))
    }

    @Test func aWeekInactive() {
        let fixture = Fixture()
        let reviewed = Date(timeIntervalSince1970: 1_750_000_000)
        fixture.center.markMonthReviewed("2025-06", mediaType: .image, now: reviewed)
        #expect(!titles(fixture, now: day(6, from: reviewed)).contains(title("daysInactive")))
        #expect(titles(fixture, now: day(7, from: reviewed)).contains(title("daysInactive")))
    }

    @Test func similarOverdueAfterTwoWeeks() {
        let fixture = Fixture()
        let reviewed = Date(timeIntervalSince1970: 1_750_000_000)
        fixture.center.markSimilarReviewActivity(monthKey: "2025-06", mediaType: .image, reviewedCount: 1,
                                                 totalCount: 1, now: reviewed)
        #expect(!titles(fixture, now: day(13, from: reviewed)).contains(title("similarPhotosOverdue")))
        #expect(titles(fixture, now: day(14, from: reviewed)).contains(title("similarPhotosOverdue")))
    }

    @Test func binWithItems() {
        let fixture = Fixture()
        #expect(titles(fixture, now: Date(), binCount: 3).contains(title("binHasItems")))
    }

    @Test func lastCleanFigures() {
        let fixture = Fixture()
        fixture.center.markCleanedNow(count: 12, cleanedBytes: 3_000_000, potentialSavingsBytes: 9_000_000,
                                      savedBytes: 4_000_000)
        let result = titles(fixture, now: Date())
        #expect(result.isSuperset(of: [title("lastCleanedCount"), title("freedLastTime"),
                                       title("potentialSavings"), title("savedLastTime")]))
    }

    @Test func monthInProgress() {
        let fixture = Fixture()
        fixture.center.markReviewActivity(monthKey: "2025-06", mediaType: .image, reviewedCount: 5, totalCount: 10)
        #expect(titles(fixture, now: Date()).contains(title("inProgressMonth")))
        fixture.center.markReviewActivity(monthKey: "2025-06", mediaType: .image, reviewedCount: 10, totalCount: 10)
        #expect(!titles(fixture, now: Date()).contains(title("inProgressMonth")))
    }

    @Test func streakCountsConsecutiveDays() {
        let fixture = Fixture()
        let start = Date(timeIntervalSince1970: 1_750_000_000)
        for offset in 0..<3 {
            fixture.center.markReviewActivity(monthKey: "2025-06", mediaType: .image, reviewedCount: 1,
                                              totalCount: 10, now: day(offset, from: start))
        }
        #expect(fixture.center.lastReviewStreakDays == 3)
        #expect(titles(fixture, now: day(2, from: start)).contains(title("reviewStreak")))

        // The same day again doesn't count; a gap starts over.
        fixture.center.markReviewActivity(monthKey: "2025-06", mediaType: .image, reviewedCount: 1, totalCount: 10,
                                          now: day(2, from: start))
        #expect(fixture.center.lastReviewStreakDays == 3)
        fixture.center.markReviewActivity(monthKey: "2025-06", mediaType: .image, reviewedCount: 1, totalCount: 10,
                                          now: day(5, from: start))
        #expect(fixture.center.lastReviewStreakDays == 1)
    }

    @Test func allTimeTotals() {
        let fixture = Fixture()
        for _ in 0..<49 { fixture.stats.recordReview(for: .image) }
        fixture.stats.recordDeletion(for: .image, bytes: 1_000_000)
        var result = titles(fixture, now: Date())
        #expect(result.isSuperset(of: [title("totalSaved"), title("totalDeleted")]))
        #expect(!result.contains(title("totalReviewed")))

        fixture.stats.recordReview(for: .video)
        result = titles(fixture, now: Date())
        #expect(result.contains(title("totalReviewed")))
    }
}
