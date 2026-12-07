//
//  OnboardingStore.swift
//  Purgio
//
//  Created by ZeynepMüslim on 22.04.2026.
//

import Foundation

final class OnboardingStore {
    static let shared = OnboardingStore()

    private let defaults: UserDefaults
    private let hasCompletedKey = "hasCompletedOnboarding"

    private convenience init() {
        self.init(defaults: .standard)
    }

    /// Test seam: a store backed by `defaults`. Production uses `.shared` (`UserDefaults.standard`).
    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    var hasCompletedOnboarding: Bool {
        get { defaults.bool(forKey: hasCompletedKey) }
        set { defaults.set(newValue, forKey: hasCompletedKey) }
    }
}
