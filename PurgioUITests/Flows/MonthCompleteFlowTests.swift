//
//  MonthCompleteFlowTests.swift
//  PurgioUITests
//
//  Reviewing every photo of December 2025 shows the month-complete state, whose primary opens the next older month.
//

import XCTest

final class MonthCompleteFlowTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testFinishingAMonthOffersTheNextOne() throws {
        let app = PurgioApp.launch()
        let deck = try MonthsListScreen(app: app).openMonth(Fixtures.december).openAllPhotos()

        let primary = app.buttons["emptyState.primary"]
        var swipes = 0
        while !primary.exists, swipes < 20 {
            XCTAssertTrue(deck.waitUntilReady(timeout: 5), "The deck stopped after \(swipes) swipes")
            deck.swipe(.right)
            swipes += 1
        }
        XCTAssertGreaterThanOrEqual(swipes, Fixtures.december.photoCount)

        XCTAssertTrue(app.staticTexts["December is done"].waitForExistence(timeout: 10),
                      "The month-complete title didn't show")
        // The primary reads "Back to Months" until the next unfinished month is found.
        XCTAssertTrue(primary.waitForLabel("label == %@", Fixtures.november.englishTitle),
                      "Primary: \(primary.label)")
        primary.tap()

        let next = DeckScreen(app: app)
        XCTAssertTrue(next.waitUntilReady(), "The next month's deck didn't open")
        XCTAssertTrue(app.navigationBars[Fixtures.november.englishTitle].waitForExistence(timeout: 5))
        XCTAssertTrue(next.waitForReviewed(0), "Stats: \(next.statsText)")
    }
}
