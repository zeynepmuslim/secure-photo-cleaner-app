//
//  SettingsStoreTests.swift
//  PurgioTests
//

import Foundation
import Testing
@testable import Purgio

@Suite("Settings store")
struct SettingsStoreTests {

    @Test func defaultsWithNothingSaved() {
        let testDefaults = TestDefaults()
        let store = SettingsStore(defaults: testDefaults.defaults)
        #expect(!store.allowInternetAccess)
        #expect(!store.skipICloudPhotos)
        #expect(!store.remindersEnabled)
        #expect(store.reminderHour == 20)
        #expect(store.reminderMinute == 0)
        #expect(store.reminderFrequency == .weekly)
        #expect(store.reminderWeekdays == [6])
        #expect(store.reminderMonthDay == 1)
        #expect(store.tablePoseControlsLayout == .trackpad)
        #expect(!store.hasShownStoreTutorial)
    }

    @Test(arguments: [(-4, 1), (0, 1), (1, 1), (15, 15), (28, 28), (29, 28), (31, 28)])
    func monthDayClampsToOneThroughTwentyEight(input: Int, expected: Int) {
        let testDefaults = TestDefaults()
        let store = SettingsStore(defaults: testDefaults.defaults)
        store.reminderMonthDay = input
        #expect(store.reminderMonthDay == expected)
    }

    @Test func hourAndMinuteClamp() {
        let testDefaults = TestDefaults()
        let store = SettingsStore(defaults: testDefaults.defaults)
        store.reminderHour = 30
        store.reminderMinute = -1
        #expect(store.reminderHour == 23)
        #expect(store.reminderMinute == 0)
    }

    @Test func emptyWeekdaysReadAsFriday() {
        let testDefaults = TestDefaults()
        let store = SettingsStore(defaults: testDefaults.defaults)
        store.reminderWeekdays = [2, 4]
        #expect(store.reminderWeekdays == [2, 4])
        store.reminderWeekdays = []
        #expect(store.reminderWeekdays == [6])
    }

    @Test func temporaryInternetOverrideRestoresOff() {
        let testDefaults = TestDefaults()
        let store = SettingsStore(defaults: testDefaults.defaults)
        store.beginTemporaryInternetOverride()
        #expect(store.allowInternetAccess)
        store.endTemporaryInternetOverride()
        #expect(!store.allowInternetAccess)
    }

    @Test func endingWithoutAnOverrideLeavesTheSettingAlone() {
        let testDefaults = TestDefaults()
        let store = SettingsStore(defaults: testDefaults.defaults)
        store.allowInternetAccess = true
        store.endTemporaryInternetOverride()
        #expect(store.allowInternetAccess)
    }

    @Test func overrideEndsOnlyOnce() {
        let testDefaults = TestDefaults()
        let store = SettingsStore(defaults: testDefaults.defaults)
        store.beginTemporaryInternetOverride()
        store.endTemporaryInternetOverride()
        store.allowInternetAccess = true
        store.endTemporaryInternetOverride()
        #expect(store.allowInternetAccess)
    }

    @Test func schedulePresets() {
        let testDefaults = TestDefaults()
        let store = SettingsStore(defaults: testDefaults.defaults)

        store.applyReminderSchedule(.dailyEvening)
        #expect(store.reminderFrequency == .daily)
        #expect(store.reminderHour == 20)

        store.applyReminderSchedule(.monthlyFirstEvening)
        #expect(store.reminderFrequency == .monthly)
        #expect(store.reminderMonthDay == 1)

        store.reminderHour = 9
        store.applyReminderSchedule(.weeklyEvening)
        #expect(store.reminderFrequency == .weekly)
        #expect(store.reminderHour == 20)
        #expect(store.reminderWeekdays == [6])
    }

    @Test func tablePoseLayoutRoundTripsAndIgnoresUnknownValues() {
        let testDefaults = TestDefaults()
        let store = SettingsStore(defaults: testDefaults.defaults)
        store.tablePoseControlsLayout = .keys
        #expect(SettingsStore(defaults: testDefaults.defaults).tablePoseControlsLayout == .keys)
        testDefaults.defaults.set("joystick", forKey: "tablePoseControlsLayout")
        #expect(store.tablePoseControlsLayout == .trackpad)
    }

    @Test func valuesLiveInTheInjectedDefaultsOnly() {
        let testDefaults = TestDefaults()
        let store = SettingsStore(defaults: testDefaults.defaults)
        store.reminderHour = 7
        #expect(testDefaults.defaults.integer(forKey: "reminderHour") == 7)
        #expect(SettingsStore(defaults: TestDefaults().defaults).reminderHour == 20)
    }
}
