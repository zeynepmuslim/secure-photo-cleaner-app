//
//  Screens.swift
//  PurgioUITests
//
//  Small screen objects over the app's accessibility identifiers. They hold no state of their own.
//

import XCTest

// MARK: - Months list

struct MonthsListScreen {
    let app: XCUIApplication

    func cell(_ month: Fixtures.Month) -> XCUIElement {
        app.cells["monthCell.\(month.key)"]
    }

    /// Opens the Photos tab and taps the month's row; skips the test when the seed is missing.
    @discardableResult
    func openMonth(_ month: Fixtures.Month, file: StaticString = #filePath, line: UInt = #line) throws -> MonthHubScreen {
        PurgioApp.select(.photos, in: app)
        let row = cell(month)
        guard row.waitForExistence(timeout: 15) else {
            throw XCTSkip(Fixtures.reseedHint)
        }
        row.tap()
        let hub = MonthHubScreen(app: app)
        XCTAssertTrue(hub.allContentCard.waitForHittable(timeout: 10), "The month hub never showed",
                      file: file, line: line)
        return hub
    }
}

// MARK: - Month hub

struct MonthHubScreen {
    let app: XCUIApplication

    func card(_ rawValue: String) -> XCUIElement { app.buttons["filterCard.\(rawValue)"] }
    var allContentCard: XCUIElement { card("allContent") }
    var continueButton: XCUIElement { app.buttons["monthHub.continue"] }

    /// Taps All Photos and waits for the deck's first card.
    @discardableResult
    func openAllPhotos(file: StaticString = #filePath, line: UInt = #line) -> DeckScreen {
        allContentCard.tap()
        let deck = DeckScreen(app: app)
        XCTAssertTrue(deck.waitUntilReady(), "The deck never finished loading", file: file, line: line)
        return deck
    }
}

// MARK: - Swipe deck

struct DeckScreen {
    enum Direction { case left, right, up }

    let app: XCUIApplication

    var deck: XCUIElement { app.element("swipeDeck") }
    var undoButton: XCUIElement { app.buttons["monthReview.undo"] }
    var historyButton: XCUIElement { app.buttons["monthReview.history"] }
    /// The one-line stats label (phones, the Duo's cover display); the inner display hides it for the pill.
    var stats: XCUIElement { app.staticTexts["monthReview.stats"] }
    /// The inner display's stats capsule, labeled "Reviewed 3 of 22. Marked for deletion: …".
    var statsPill: XCUIElement { app.staticTexts["monthReview.statsPill"] }
    /// Whichever stats view shows, for failure messages.
    var statsText: String {
        if statsPill.exists { return statsPill.label }
        return stats.exists ? stats.label : "(no stats shown)"
    }
    var bin: XCUIElement { app.buttons["floatingBinButton"] }
    var storeTutorial: XCUIElement { app.element("storeTutorialSheet") }

    func waitUntilReady(timeout: TimeInterval = 20) -> Bool {
        deck.waitForHittable(timeout: timeout)
    }

    /// Drags from the deck's center far enough and fast enough to pass `SwipeDecision`'s thresholds, then waits for
    /// the fly-off (0.4 s) and the input lock after it.
    func swipe(_ direction: Direction) {
        let start = deck.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let offset: CGVector
        switch direction {
        case .left: offset = CGVector(dx: -260, dy: 0)
        case .right: offset = CGVector(dx: 260, dy: 0)
        case .up: offset = CGVector(dx: 0, dy: -320)
        }
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(offset), withVelocity: .fast,
                    thenHoldForDuration: 0)
        Thread.sleep(forTimeInterval: 0.9)
    }

    /// The reviewed count: the pill's "Reviewed 3 of 22. …" (English) or the label's "3/22 | …"; nil when neither
    /// can be read.
    var reviewedCount: Int? {
        if statsPill.exists {
            let words = statsPill.label.split(separator: " ")
            guard let index = words.firstIndex(of: "Reviewed"), index + 1 < words.count else { return nil }
            return Int(words[index + 1])
        }
        guard stats.exists else { return nil }
        let text = stats.label
        guard let slash = text.firstIndex(of: "/") else { return nil }
        let digits = text[..<slash].reversed().prefix { $0.isNumber }
        return Int(String(digits.reversed()))
    }

    func waitForReviewed(_ count: Int, timeout: TimeInterval = 5) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if reviewedCount == count { return true }
            Thread.sleep(forTimeInterval: 0.2)
        }
        return reviewedCount == count
    }
}

// MARK: - Undo history

struct UndoHistoryScreen {
    let app: XCUIApplication

    var table: XCUIElement { app.tables["undoHistory.table"] }
    var rows: XCUIElementQuery { table.cells }

    func detailButton(_ name: String) -> XCUIElement { app.buttons["historyDetail.\(name)"] }
}

// MARK: - Delete bin

struct DeleteBinScreen {
    let app: XCUIApplication

    var grid: XCUIElement { app.collectionViews["deleteBin.grid"] }
    var editButton: XCUIElement { app.buttons["deleteBin.edit"] }
    var removeButton: XCUIElement { app.buttons["deleteBin.remove"] }
    var bin: XCUIElement { app.buttons["floatingBinButton"] }
    var primaryAction: XCUIElement { app.buttons["emptyState.primary"] }
    var secondaryAction: XCUIElement { app.buttons["emptyState.secondary"] }
}

// MARK: - Settings

struct SettingsScreen {
    let app: XCUIApplication

    /// The rows' switches are labeled "<title>, <subtitle>".
    var internetSwitch: XCUIElement {
        app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Internet Access")).firstMatch
    }
    var skipICloudSwitch: XCUIElement {
        app.switches.matching(NSPredicate(format: "label BEGINSWITH %@", "Skip iCloud Photos")).firstMatch
    }
}
