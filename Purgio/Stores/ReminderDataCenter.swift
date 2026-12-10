//
//  ReminderDataCenter.swift
//  Purgio
//
//  Created by ZeynepMüslim on 25.01.2026.
//

import Foundation
import Photos

// MARK: - Strings

private enum Strings {
    static let monthSinceCleanup1 = NSLocalizedString("reminder.monthSinceCleanup1", comment: "Notification: over a month since cleanup")
    static let monthSinceCleanup2 = NSLocalizedString("reminder.monthSinceCleanup2", comment: "Notification: photos piling up")
    static let monthSinceCleanup3 = NSLocalizedString("reminder.monthSinceCleanup3", comment: "Notification: month without cleaning")
    static func binHasItems1(count: Int) -> String {
        String.localizedStringWithFormat(NSLocalizedString("reminder.binHasItems1", comment: "Notification: bin has items, clear now"), count)
    }
    static func binHasItems2(count: Int) -> String {
        String.localizedStringWithFormat(NSLocalizedString("reminder.binHasItems2", comment: "Notification: items waiting in bin"), count)
    }
    static func binHasItems3(count: Int) -> String {
        String.localizedStringWithFormat(NSLocalizedString("reminder.binHasItems3", comment: "Notification: items ready to delete"), count)
    }
    static func lastCleanedCount(count: Int) -> String {
        String.localizedStringWithFormat(NSLocalizedString("reminder.lastCleanedCount", comment: "Notification: last cleaned count challenge"), count)
    }
    static func freedLastTime(size: String) -> String {
        String(format: NSLocalizedString("reminder.freedLastTime", comment: "Notification: freed space last time"), size)
    }
    static func potentialSavings(size: String) -> String {
        String(format: NSLocalizedString("reminder.potentialSavings", comment: "Notification: potential savings"), size)
    }
    static func savedLastTime(size: String) -> String {
        String(format: NSLocalizedString("reminder.savedLastTime", comment: "Notification: saved space last time"), size)
    }
    static func daysInactive(days: Int) -> String {
        String.localizedStringWithFormat(NSLocalizedString("reminder.daysInactive", comment: "Notification: days since last review"), days)
    }
    static func inProgressMonth(percent: Int, month: String) -> String {
        String(format: NSLocalizedString("reminder.inProgressMonth", comment: "Notification: in-progress month with percent"), percent, month)
    }
    static func reviewStreak(days: Int) -> String {
        String.localizedStringWithFormat(NSLocalizedString("reminder.reviewStreak", comment: "Notification: review streak days"), days)
    }
    static let similarPhotosOverdue = NSLocalizedString("reminder.similarPhotosOverdue", comment: "Notification: similar photos waiting")
    static func totalSaved(size: String) -> String {
        String(format: NSLocalizedString("reminder.totalSaved", comment: "Notification: total saved so far"), size)
    }
    static func totalDeleted(count: Int) -> String {
        String.localizedStringWithFormat(NSLocalizedString("reminder.totalDeleted", comment: "Notification: total deleted photos"), count)
    }
    static func totalReviewed(count: Int) -> String {
        String.localizedStringWithFormat(NSLocalizedString("reminder.totalReviewed", comment: "Notification: total reviewed photos"), count)
    }

    enum Title {
        static let monthSinceCleanup = NSLocalizedString("notification.title.monthSinceCleanup", comment: "Reminder notification title")
        static let binHasItems = NSLocalizedString("notification.title.binHasItems", comment: "Reminder notification title")
        static let lastCleanedCount = NSLocalizedString("notification.title.lastCleanedCount", comment: "Reminder notification title")
        static let freedLastTime = NSLocalizedString("notification.title.freedLastTime", comment: "Reminder notification title")
        static let potentialSavings = NSLocalizedString("notification.title.potentialSavings", comment: "Reminder notification title")
        static let savedLastTime = NSLocalizedString("notification.title.savedLastTime", comment: "Reminder notification title")
        static let daysInactive = NSLocalizedString("notification.title.daysInactive", comment: "Reminder notification title")
        static let inProgressMonth = NSLocalizedString("notification.title.inProgressMonth", comment: "Reminder notification title")
        static let reviewStreak = NSLocalizedString("notification.title.reviewStreak", comment: "Reminder notification title")
        static let similarPhotosOverdue = NSLocalizedString("notification.title.similarPhotosOverdue", comment: "Reminder notification title")
        static let totalSaved = NSLocalizedString("notification.title.totalSaved", comment: "Reminder notification title")
        static let totalDeleted = NSLocalizedString("notification.title.totalDeleted", comment: "Reminder notification title")
        static let totalReviewed = NSLocalizedString("notification.title.totalReviewed", comment: "Reminder notification title")
    }
}

struct ReminderEntry {
    let title: String
    let body: String
}

final class ReminderDataCenter {
    static let shared = ReminderDataCenter()

    private let storageQueue = DispatchQueue(label: "com.galary.ReminderDataCenter.storage")
    private let fileURL: URL

    private struct ReminderData: Codable {
        var lastCleanDate: Date? = nil
        var lastCleanedCount: Int = 0
        var lastCleanedBytes: Int64 = 0
        var lastReviewDate: Date? = nil
        var lastReviewMediaTypeRaw: String? = nil
        var lastReviewStreakDays: Int = 0
        var lastReviewStreakDate: Date? = nil
        var lastReviewMonthKey: String? = nil
        var reviewProgressByMonth: [String: Double] = [:]
        var lastSimilarReviewDate: Date? = nil
        var lastReminderSentAt: Date? = nil
        var reminderOpenCount: Int = 0
        var lastPotentialSavingsBytes: Int64 = 0
        var lastStorageSavedBytes: Int64 = 0
    }

    private var data = ReminderData()
    private var persistWorkItem: DispatchWorkItem?
    private var notifyWorkItem: DispatchWorkItem?

    private convenience init() {
        self.init(directory: StoragePaths.purgio)
    }

    /// Test seam: a store backed by `directory/reminderData.json`. Production uses `.shared`.
    init(directory: URL) {
        fileURL = directory.appendingPathComponent("reminderData.json")
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true)

        if let fileData = try? Data(contentsOf: fileURL),
            let decoded = try? JSONDecoder().decode(ReminderData.self, from: fileData)
        {
            data = decoded
        }
    }

    private func persistToDisk() {
        persistWorkItem?.cancel()
        let snapshot = data
        let url = fileURL
        let item = DispatchWorkItem {
            Self.write(snapshot, to: url)
        }
        persistWorkItem = item
        storageQueue.asyncAfter(deadline: .now() + 0.3, execute: item)
    }

    private static func write(_ snapshot: ReminderData, to url: URL) {
        if let fileData = try? JSONEncoder().encode(snapshot) {
            try? fileData.write(to: url, options: [.atomic])
        }
    }

    #if DEBUG
    /// Tests only: writes the pending change now instead of after the debounce.
    func flush() {
        assert(Thread.isMainThread)
        persistWorkItem?.cancel()
        persistWorkItem = nil
        let snapshot = data
        let url = fileURL
        storageQueue.sync {
            Self.write(snapshot, to: url)
        }
    }
    #endif

    var lastCleanDate: Date? {
        get { data.lastCleanDate }
        set {
            assert(Thread.isMainThread)
            guard newValue != data.lastCleanDate else { return }
            data.lastCleanDate = newValue
            persistToDisk()
            notifyChange()
        }
    }

    var lastCleanedCount: Int {
        get { data.lastCleanedCount }
        set {
            assert(Thread.isMainThread)
            guard newValue != data.lastCleanedCount else { return }
            data.lastCleanedCount = newValue
            persistToDisk()
            notifyChange()
        }
    }

    var lastCleanedBytes: Int64 {
        get { data.lastCleanedBytes }
        set {
            assert(Thread.isMainThread)
            guard newValue != data.lastCleanedBytes else { return }
            data.lastCleanedBytes = newValue
            persistToDisk()
            notifyChange()
        }
    }

    var lastReviewDate: Date? {
        get { data.lastReviewDate }
        set {
            assert(Thread.isMainThread)
            guard newValue != data.lastReviewDate else { return }
            data.lastReviewDate = newValue
            persistToDisk()
            notifyChange()
        }
    }

    var lastReviewMediaType: PHAssetMediaType? {
        get {
            guard let raw = data.lastReviewMediaTypeRaw else { return nil }
            return raw == "video" ? .video : .image
        }
        set {
            assert(Thread.isMainThread)
            let raw = newValue.map { $0 == .video ? "video" : "image" }
            guard raw != data.lastReviewMediaTypeRaw else { return }
            data.lastReviewMediaTypeRaw = raw
            persistToDisk()
            notifyChange()
        }
    }

    var lastReviewStreakDays: Int {
        get { max(0, data.lastReviewStreakDays) }
        set {
            assert(Thread.isMainThread)
            let clamped = max(0, newValue)
            guard clamped != data.lastReviewStreakDays else { return }
            data.lastReviewStreakDays = clamped
            persistToDisk()
            notifyChange()
        }
    }

    var lastReviewMonthKey: String? {
        get { data.lastReviewMonthKey }
        set {
            assert(Thread.isMainThread)
            guard newValue != data.lastReviewMonthKey else { return }
            data.lastReviewMonthKey = newValue
            persistToDisk()
            notifyChange()
        }
    }

    var reviewProgressByMonth: [String: Double] {
        get { data.reviewProgressByMonth }
        set {
            assert(Thread.isMainThread)
            guard newValue != data.reviewProgressByMonth else { return }
            data.reviewProgressByMonth = newValue
            persistToDisk()
            notifyChange()
        }
    }

    var lastSimilarReviewDate: Date? {
        get { data.lastSimilarReviewDate }
        set {
            assert(Thread.isMainThread)
            guard newValue != data.lastSimilarReviewDate else { return }
            data.lastSimilarReviewDate = newValue
            persistToDisk()
            notifyChange()
        }
    }

    var lastReminderSentAt: Date? {
        get { data.lastReminderSentAt }
        set {
            assert(Thread.isMainThread)
            guard newValue != data.lastReminderSentAt else { return }
            data.lastReminderSentAt = newValue
            persistToDisk()
            notifyChange()
        }
    }

    var reminderOpenCount: Int {
        get { data.reminderOpenCount }
        set {
            assert(Thread.isMainThread)
            let clamped = max(0, newValue)
            guard clamped != data.reminderOpenCount else { return }
            data.reminderOpenCount = clamped
            persistToDisk()
            notifyChange()
        }
    }

    var lastPotentialSavingsBytes: Int64 {
        get { data.lastPotentialSavingsBytes }
        set {
            assert(Thread.isMainThread)
            guard newValue != data.lastPotentialSavingsBytes else { return }
            data.lastPotentialSavingsBytes = newValue
            persistToDisk()
            notifyChange()
        }
    }

    var lastStorageSavedBytes: Int64 {
        get { data.lastStorageSavedBytes }
        set {
            assert(Thread.isMainThread)
            guard newValue != data.lastStorageSavedBytes else { return }
            data.lastStorageSavedBytes = newValue
            persistToDisk()
            notifyChange()
        }
    }

    func markCleanedNow(count: Int, cleanedBytes: Int64 = 0, potentialSavingsBytes: Int64 = 0, savedBytes: Int64 = 0,
                        now: Date = Date()) {
        assert(Thread.isMainThread)
        data.lastCleanDate = now
        data.lastCleanedCount = count
        data.lastCleanedBytes = cleanedBytes
        data.lastPotentialSavingsBytes = potentialSavingsBytes
        data.lastStorageSavedBytes = savedBytes
        persistToDisk()
        notifyChange()
    }

    func markMonthReviewed(_ monthKey: String, mediaType: PHAssetMediaType, now: Date = Date()) {
        assert(Thread.isMainThread)
        data.lastReviewMonthKey = monthKey
        data.lastReviewMediaTypeRaw = mediaType == .video ? "video" : "image"
        data.lastReviewDate = now
        updateReviewStreakInternal(now: now)
        persistToDisk()
        notifyChange()
    }

    func markReviewActivity(monthKey: String, mediaType: PHAssetMediaType, reviewedCount: Int, totalCount: Int,
                            now: Date = Date()) {
        assert(Thread.isMainThread)
        data.lastReviewMonthKey = monthKey
        data.lastReviewMediaTypeRaw = mediaType == .video ? "video" : "image"
        data.lastReviewDate = now
        updateReviewStreakInternal(now: now)
        updateReviewProgressInternal(monthKey: monthKey, reviewedCount: reviewedCount, totalCount: totalCount)
        persistToDisk()
        notifyChange()
    }

    func markSimilarReviewActivity(monthKey: String, mediaType: PHAssetMediaType, reviewedCount: Int,
                                   totalCount: Int, now: Date = Date()) {
        assert(Thread.isMainThread)
        data.lastSimilarReviewDate = now
        data.lastReviewMonthKey = monthKey
        data.lastReviewMediaTypeRaw = mediaType == .video ? "video" : "image"
        data.lastReviewDate = now
        updateReviewStreakInternal(now: now)
        updateReviewProgressInternal(monthKey: monthKey, reviewedCount: reviewedCount, totalCount: totalCount)
        persistToDisk()
        notifyChange()
    }

    func updateReviewProgress(monthKey: String, reviewedCount: Int, totalCount: Int) {
        assert(Thread.isMainThread)
        guard totalCount > 0 else { return }
        let progress = min(1.0, max(0.0, Double(reviewedCount) / Double(totalCount)))
        guard data.reviewProgressByMonth[monthKey] != progress else { return }
        data.reviewProgressByMonth[monthKey] = progress
        persistToDisk()
        notifyChange()
    }

    func markReminderScheduledNowForTesting() {
        data.lastReminderSentAt = Date()
    }

    func recordReminderOpened() {
        assert(Thread.isMainThread)
        reminderOpenCount += 1
    }

    /// The reminder texts the user's activity earns, shuffled; `fallback` when none apply.
    /// `now`, `binCount` and `stats` are test seams with the live values as defaults.
    func notificationMessages(fallback: [ReminderEntry], now: Date = Date(),
                              binCount: Int = DeleteBinStore.shared.count,
                              stats: StatsStore = .shared) -> [ReminderEntry] {
        var entries: [ReminderEntry] = []

        // Signal 1: 30+ days since last clean
        if let lastCleanDate = lastCleanDate,
            let days = daysSince(date: lastCleanDate, now: now),
            days >= 30
        {
            let options = [
                Strings.monthSinceCleanup1,
                Strings.monthSinceCleanup2,
                Strings.monthSinceCleanup3,
            ]
            entries.append(makeEntry(title: Strings.Title.monthSinceCleanup, body: options.randomElement()!))
        }

        // Signal 2: Bin has items
        if binCount > 0 {
            let count = binCount
            let options = [
                Strings.binHasItems1(count: count),
                Strings.binHasItems2(count: count),
                Strings.binHasItems3(count: count),
            ]
            entries.append(makeEntry(title: Strings.Title.binHasItems, body: options.randomElement()!))
        }

        // Signal 3: Last cleaned count
        if lastCleanedCount > 0 {
            let body = Strings.lastCleanedCount(count: lastCleanedCount)
            entries.append(makeEntry(title: Strings.Title.lastCleanedCount, body: body))
        }

        // Signal 4: Last cleaned bytes
        if lastCleanedBytes > 0 {
            let formatted = lastCleanedBytes.formattedBytes()
            let body = Strings.freedLastTime(size: formatted)
            entries.append(makeEntry(title: Strings.Title.freedLastTime, body: body))
        }

        // Signal 5: Potential savings
        if lastPotentialSavingsBytes > 0 {
            let formatted = lastPotentialSavingsBytes.formattedBytes()
            let body = Strings.potentialSavings(size: formatted)
            entries.append(makeEntry(title: Strings.Title.potentialSavings, body: body))
        }

        // Signal 6: Storage saved last time
        if lastStorageSavedBytes > 0 {
            let formatted = lastStorageSavedBytes.formattedBytes()
            let body = Strings.savedLastTime(size: formatted)
            entries.append(makeEntry(title: Strings.Title.savedLastTime, body: body))
        }

        // Signal 7: 7+ days inactive
        if let lastReviewDate = lastReviewDate,
            let days = daysSince(date: lastReviewDate, now: now),
            days >= 7
        {
            let body = Strings.daysInactive(days: days)
            entries.append(makeEntry(title: Strings.Title.daysInactive, body: body))
        }

        // Signal 8: In-progress month
        if let monthKey = lastReviewMonthKey,
            let progress = reviewProgressByMonth[monthKey],
            progress > 0.0, progress < 1.0
        {
            let percent = Int(progress * 100)
            let displayMonth = formattedMonthName(monthKey)
            let body = Strings.inProgressMonth(percent: percent, month: displayMonth)
            entries.append(makeEntry(title: Strings.Title.inProgressMonth, body: body))
        }

        // Signal 9: Review streak
        if lastReviewStreakDays >= 3 {
            let body = Strings.reviewStreak(days: lastReviewStreakDays)
            entries.append(makeEntry(title: Strings.Title.reviewStreak, body: body))
        }

        // Signal 10: Similar photos overdue
        if let lastSimilarReviewDate = lastSimilarReviewDate,
            let days = daysSince(date: lastSimilarReviewDate, now: now),
            days >= 14
        {
            let body = Strings.similarPhotosOverdue
            entries.append(makeEntry(title: Strings.Title.similarPhotosOverdue, body: body))
        }

        // Motivational signals from all-time stats

        if stats.spaceSavedBytes > 0 {
            let formatted = stats.spaceSavedBytes.formattedBytes()
            let body = Strings.totalSaved(size: formatted)
            entries.append(makeEntry(title: Strings.Title.totalSaved, body: body))
        }

        if stats.totalDeleted > 0 {
            let body = Strings.totalDeleted(count: stats.totalDeleted)
            entries.append(makeEntry(title: Strings.Title.totalDeleted, body: body))
        }

        if stats.totalReviewed >= 50 {
            let body = Strings.totalReviewed(count: stats.totalReviewed)
            entries.append(makeEntry(title: Strings.Title.totalReviewed, body: body))
        }

        if entries.isEmpty {
            return fallback
        }

        return entries.shuffled()
    }

    private func makeEntry(title: String, body: String) -> ReminderEntry {
        ReminderEntry(title: title, body: body)
    }

    func exampleMessagesForAllSignals() -> [String] {   // onşy investigate the possibale messages, just for print
        return [
            "It's been over a month since your last cleanup. Time for a fresh start!",
            "Your Delete Bin has 42 items. Clear it now to free up space!",
            "Last time you cleaned 120 items — ready to beat that?",
            "You freed 1.2 GB last time. Ready for another round?",
            "You could free up 500 MB right now. Just a few taps!",
            "It's been 12 days since your last review. Your photos miss you!",
            "Almost there! You're 65% through January 2024.",
            "You're on a 5-day review streak. Keep it going!",
            "Similar photos are waiting. Clean duplicates in minutes.",
            "You've saved 2.5 GB so far. Keep your library clean!",
            "You've cleaned 350 photos so far. Nice work!",
            "You've reviewed 1200 photos. Keep the momentum!"
        ]
    }

    private func updateReviewStreakInternal(now: Date) {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        if let lastDate = data.lastReviewStreakDate {
            let lastDay = calendar.startOfDay(for: lastDate)
            if lastDay == today { return }
            if let days = calendar.dateComponents([.day], from: lastDay, to: today).day, days == 1 {
                data.lastReviewStreakDays = max(0, data.lastReviewStreakDays + 1)
            } else {
                data.lastReviewStreakDays = 1
            }
        } else {
            data.lastReviewStreakDays = 1
        }
        data.lastReviewStreakDate = today
    }

    private func updateReviewProgressInternal(monthKey: String, reviewedCount: Int, totalCount: Int) {
        guard totalCount > 0 else { return }
        let progress = min(1.0, max(0.0, Double(reviewedCount) / Double(totalCount)))
        data.reviewProgressByMonth[monthKey] = progress
    }

    private func daysSince(date: Date, now: Date) -> Int? {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: date)
        let end = calendar.startOfDay(for: now)
        return calendar.dateComponents([.day], from: start, to: end).day
    }

    private static let monthInputFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM"
        return f
    }()

    private static let monthOutputFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "MMMM yyyy"
        return f
    }()

    private func formattedMonthName(_ monthKey: String) -> String {
        guard let date = Self.monthInputFormatter.date(from: monthKey) else { return monthKey }
        return Self.monthOutputFormatter.string(from: date)
    }

    private func notifyChange() {
        notifyWorkItem?.cancel()
        let item = DispatchWorkItem {
            NotificationCenter.default.post(name: .reminderDataCenterDidChange, object: nil)
        }
        notifyWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: item)
    }
}

extension Notification.Name {
    static let reminderDataCenterDidChange = Notification.Name("reminderDataCenterDidChange")
}
