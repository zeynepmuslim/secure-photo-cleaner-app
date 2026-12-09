//
//  ReminderNotificationService.swift
//  Purgio
//
//  Created by ZeynepMüslim on 31.01.2026.
//

import Foundation
import UserNotifications

enum ReminderFrequency: String {
    case daily
    case weekly
    case monthly
}

extension Notification.Name {
    static let notificationDeepLinkToDeleteBin = Notification.Name("notificationDeepLinkToDeleteBin")
}

final class ReminderNotificationService: NSObject {
    static let shared = ReminderNotificationService()

    static let categoryIdentifier = "CLEANUP_REMINDER"
    static let actionCleanNow = "CLEAN_NOW_ACTION"
    static let actionSnooze = "SNOOZE_ACTION"
    private static let snoozeRequestId = "cleanupReminder.snooze"

    private let center = UNUserNotificationCenter.current()
    private let settingsStore = SettingsStore.shared
    private let dataCenter = ReminderDataCenter.shared

    #if DEBUG
        private let snoozeInterval: TimeInterval = 90   // 1.5 dakika
    #else
        private let snoozeInterval: TimeInterval = 3600   // 1 saat
    #endif

    private override init() {
        super.init()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDataCenterChange),
            name: .reminderDataCenterDidChange,
            object: nil
        )
    }

    struct ReminderSchedule {
        let hour: Int
        let minute: Int
        let frequency: ReminderFrequency
        let weekdays: [Int]
        let monthDay: Int
    }

    /// One scheduled reminder: its request id and the calendar components it repeats on.
    struct ReminderTrigger: Equatable {
        let requestId: String
        let dateComponents: DateComponents
    }

    static let requestIdPrefix = "cleanupReminder"

    /// The repeating trigger for `schedule`. The minute is random (0…59) and a weekly reminder
    /// lands on one random weekday (1…7, Sunday first); the schedule's own minute and weekdays
    /// aren't used yet (see CLAUDE.md, Known issues).
    static func trigger<G: RandomNumberGenerator>(for schedule: ReminderSchedule,
                                                  using generator: inout G) -> ReminderTrigger {
        let minute = Int.random(in: 0...59, using: &generator)
        var components = DateComponents()
        components.hour = schedule.hour
        components.minute = minute
        let suffix: String
        switch schedule.frequency {
        case .daily:
            suffix = "daily"
        case .weekly:
            let weekday = Int.random(in: 1...7, using: &generator)
            components.weekday = weekday
            suffix = "weekly_\(weekday)"
        case .monthly:
            components.day = schedule.monthDay
            suffix = "monthly"
        }
        return ReminderTrigger(requestId: "\(requestIdPrefix).\(suffix)", dateComponents: components)
    }

    private let fallbackEntries: [ReminderEntry] = {
        let title = NSLocalizedString("notification.title.fallback", comment: "Generic fallback notification title")
        let bodies = [
            NSLocalizedString("notification.fallback1", comment: "Fallback notification: library cleanup"),
            NSLocalizedString("notification.fallback2", comment: "Fallback notification: tidy up"),
            NSLocalizedString("notification.fallback3", comment: "Fallback notification: free up space"),
            NSLocalizedString("notification.fallback4", comment: "Fallback notification: screenshots and duplicates"),
            NSLocalizedString("notification.fallback5", comment: "Fallback notification: review recent"),
            NSLocalizedString("notification.fallback6", comment: "Fallback notification: stay organized"),
            NSLocalizedString("notification.fallback7", comment: "Fallback notification: remove unneeded"),
            NSLocalizedString("notification.fallback8", comment: "Fallback notification: fresh start"),
        ]
        return bodies.map { ReminderEntry(title: title, body: $0) }
    }()

    func requestAuthorization(completion: @escaping (Bool) -> Void) {
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            DispatchQueue.main.async {
                completion(granted)
            }
        }
    }

    func syncScheduleIfNeeded() {
        if settingsStore.remindersEnabled {
            scheduleReminders()
        } else {
            removeScheduledReminders()
        }
    }

    func scheduleReminders() {
        removeScheduledReminders()
        dataCenter.markReminderScheduledNowForTesting()

        let schedule = ReminderSchedule(
            hour: settingsStore.reminderHour,
            minute: settingsStore.reminderMinute,
            frequency: settingsStore.reminderFrequency,
            weekdays: settingsStore.reminderWeekdays,
            monthDay: settingsStore.reminderMonthDay
        )

        var entries = dataCenter.notificationMessages(fallback: fallbackEntries)

        if let randomFallback = fallbackEntries.randomElement(),
            !entries.contains(where: { $0.body == randomFallback.body })
        {
            entries.append(randomFallback)
        }

        var generator = SystemRandomNumberGenerator()
        let plan = Self.trigger(for: schedule, using: &generator)
        let entry = entries.randomElement() ?? fallbackEntries[0]
        let trigger = UNCalendarNotificationTrigger(dateMatching: plan.dateComponents, repeats: true)
        addRequest(identifier: plan.requestId, content: makeContent(entry: entry), trigger: trigger)
    }

    private func makeContent(entry: ReminderEntry) -> UNNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = entry.title
        content.body = entry.body
        content.sound = .default
        content.categoryIdentifier = Self.categoryIdentifier
        return content
    }

    private func addRequest(identifier: String, content: UNNotificationContent, trigger: UNNotificationTrigger) {
        let request = UNNotificationRequest(
            identifier: identifier,
            content: content,
            trigger: trigger
        )
        center.add(request)
    }

    private func removeScheduledReminders() {
        center.getPendingNotificationRequests { requests in
            let requestIdPrefix = Self.requestIdPrefix
            let identifiers =
                requests
                .map { $0.identifier }
                .filter { $0.hasPrefix(requestIdPrefix) }
            if !identifiers.isEmpty {
                self.center.removePendingNotificationRequests(withIdentifiers: identifiers)
            }
        }
    }

    func debugPrintSampleReminders() {
        let generated = dataCenter.notificationMessages(fallback: fallbackEntries)
        print("[ReminderDebug] Generated reminders:")
        for entry in generated {
            print("[ReminderDebug] - [\(entry.title)] \(entry.body)")
        }
        let examples = dataCenter.exampleMessagesForAllSignals()
        print("[ReminderDebug] Example reminders:")
        for message in examples {
            print("[ReminderDebug] - \(message)")
        }
    }

    @objc private func handleDataCenterChange() {
        guard settingsStore.remindersEnabled else { return }
        scheduleReminders()
    }

    func registerCategories() {
        let cleanNowAction = UNNotificationAction(
            identifier: Self.actionCleanNow,
            title: NSLocalizedString("notification.cleanNow", comment: "Clean now notification action"),
            options: .foreground
        )
        let snoozeAction = UNNotificationAction(
            identifier: Self.actionSnooze,
            title: NSLocalizedString("notification.snooze", comment: "Snooze notification action"),
            options: []
        )
        let category = UNNotificationCategory(
            identifier: Self.categoryIdentifier,
            actions: [cleanNowAction, snoozeAction],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])
    }

    private func scheduleSnooze() {
        let entries = dataCenter.notificationMessages(fallback: fallbackEntries)
        let entry = entries.randomElement() ?? fallbackEntries[0]
        let content = makeContent(entry: entry)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: snoozeInterval, repeats: false)
        let request = UNNotificationRequest(
            identifier: Self.snoozeRequestId,
            content: content,
            trigger: trigger
        )
        center.add(request)
    }
}

// MARK: - Debug Helpers

#if DEBUG
    extension ReminderNotificationService {
        private static let testRequestId = "cleanupReminder.test"

        func scheduleTestNotification(afterSeconds seconds: TimeInterval = 5) {
            let entries = dataCenter.notificationMessages(fallback: fallbackEntries)
            let entry = entries.randomElement() ?? fallbackEntries[0]
            let content = makeContent(entry: entry)
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
            let request = UNNotificationRequest(
                identifier: Self.testRequestId,
                content: content,
                trigger: trigger
            )
            center.removePendingNotificationRequests(withIdentifiers: [Self.testRequestId])
            center.add(request)
        }

        func getPendingCount(completion: @escaping (Int) -> Void) {
            center.getPendingNotificationRequests { requests in
                let count = requests.filter { $0.identifier.hasPrefix(Self.requestIdPrefix) }.count
                DispatchQueue.main.async { completion(count) }
            }
        }
    }
#endif

// MARK: - UNUserNotificationCenterDelegate

extension ReminderNotificationService: UNUserNotificationCenterDelegate {

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let identifier = response.notification.request.identifier
        guard identifier.hasPrefix(Self.requestIdPrefix) else {
            completionHandler()
            return
        }

        switch response.actionIdentifier {
        case Self.actionSnooze:
            scheduleSnooze()
            completionHandler()
            return

        case UNNotificationDefaultActionIdentifier, Self.actionCleanNow:
            dataCenter.recordReminderOpened()
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .notificationDeepLinkToDeleteBin, object: nil)
            }
            completionHandler()

        default:
            completionHandler()
        }
    }
}
