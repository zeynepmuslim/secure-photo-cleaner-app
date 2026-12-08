//
//  PurgioApp.swift
//  PurgioUITests
//
//  Launches Purgio for a UI test: `-uiTesting` (fresh app data, onboarding done, no splash) in a fixed language.
//  The photo library must be seeded first: Scripts/seed-simulator-photos.sh <udid>.
//

import XCTest

enum PurgioApp {

    enum Language: String {
        case english = "en"
        case turkish = "tr"

        var locale: String { self == .english ? "en_US" : "tr_TR" }
    }

    /// The tabs, by their items' identifiers (`tab.<name>`, set in SceneDelegate). Not by tab bar: on the Duo's cover
    /// display the tabs sit in the system's vertical side bar, which XCUITest reports as a toolbar, not a tab bar.
    enum Tab: String {
        case home, photos, videos, settings

        var identifier: String { "tab.\(rawValue)" }
    }

    /// Launches the app with clean data. `showsOnboarding` keeps onboarding not done, so it shows.
    @discardableResult
    static func launch(language: Language = .english, showsOnboarding: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        var arguments = ["-uiTesting", "-AppleLanguages", "(\(language.rawValue))", "-AppleLocale", language.locale]
        if showsOnboarding {
            arguments.append("-uiTestingOnboarding")
        }
        app.launchArguments = arguments
        app.launch()
        XCTAssertTrue(tabButton(.home, in: app).waitForExistence(timeout: 15), "The tabs never showed")
        if !showsOnboarding {
            allowPhotoAccessIfAsked(app)
        }
        return app
    }

    /// Fallback for a simulator whose grant didn't take: the photo access sheet's button, then the system prompt.
    static func allowPhotoAccessIfAsked(_ app: XCUIApplication) {
        let sheetButton = app.buttons["askPermission.allow"]
        guard sheetButton.waitForExistence(timeout: 2) else { return }
        sheetButton.tap()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        for title in ["Allow Full Access", "Allow Access to All Photos", "Allow"] {
            let button = springboard.alerts.buttons[title]
            if button.waitForExistence(timeout: 3) {
                button.tap()
                break
            }
        }
    }

    static func tabButton(_ tab: Tab, in app: XCUIApplication) -> XCUIElement {
        app.buttons[tab.identifier].firstMatch
    }

    static func select(_ tab: Tab, in app: XCUIApplication) {
        let button = tabButton(tab, in: app)
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        button.tap()
    }
}

extension XCUIElement {

    /// Waits until the element is gone (or hidden from accessibility).
    @discardableResult
    func waitForNonExistence(timeout: TimeInterval) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// Waits until the element exists and can be tapped (views fading in from alpha 0 exist late).
    @discardableResult
    func waitForHittable(timeout: TimeInterval) -> Bool {
        let expectation = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND hittable == true"), object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }

    /// Waits until the element's label matches the predicate format, e.g. `label == "+1"`.
    @discardableResult
    func waitForLabel(_ format: String, _ args: CVarArg..., timeout: TimeInterval = 10) -> Bool {
        let predicate = NSPredicate(format: format, argumentArray: args)
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: self)
        return XCTWaiter().wait(for: [expectation], timeout: timeout) == .completed
    }
}

extension XCUIApplication {

    /// Any element by accessibility identifier, whatever its type.
    func element(_ identifier: String) -> XCUIElement {
        descendants(matching: .any)[identifier].firstMatch
    }
}
