//
//  UserDefaultsFlagTests.swift
//  PurgioTests
//
//  The onboarding flag and the dashboard's "has generated a card" flag.
//

import Foundation
import Testing
@testable import Purgio

@Suite("UserDefaults flags")
struct UserDefaultsFlagTests {

    @Test func onboardingStartsNotCompleted() {
        let testDefaults = TestDefaults()
        #expect(!OnboardingStore(defaults: testDefaults.defaults).hasCompletedOnboarding)
    }

    @Test func onboardingCompletionPersistsInTheInjectedDefaults() {
        let testDefaults = TestDefaults()
        OnboardingStore(defaults: testDefaults.defaults).hasCompletedOnboarding = true
        #expect(OnboardingStore(defaults: testDefaults.defaults).hasCompletedOnboarding)
        #expect(testDefaults.defaults.bool(forKey: "hasCompletedOnboarding"))
    }

    @Test func dashboardFlagReadsTheInjectedDefaults() {
        let testDefaults = TestDefaults()
        let manager = DashboardCardManager(defaults: testDefaults.defaults)
        #expect(!manager.hasEverGeneratedContent)
        testDefaults.defaults.set(true, forKey: "hasGeneratedDashboardCard")
        #expect(manager.hasEverGeneratedContent)
    }
}
