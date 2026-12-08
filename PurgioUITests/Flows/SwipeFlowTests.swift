//
//  SwipeFlowTests.swift
//  PurgioUITests
//
//  Left marks for the bin, right keeps, up stores; the store tutorial shows on the first store only.
//

import XCTest

final class SwipeFlowTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testSwipesUpdateBinStatsAndStoreTutorialOnce() throws {
        let app = PurgioApp.launch()
        let deck = try MonthsListScreen(app: app).openMonth(Fixtures.november).openAllPhotos()
        XCTAssertTrue(deck.waitForReviewed(0), "Stats: \(deck.statsText)")

        deck.swipe(.left)
        XCTAssertTrue(deck.bin.waitForLabel("label == %@", "+1"), "Bin label: \(deck.bin.label)")
        XCTAssertTrue(deck.waitForReviewed(1), "Stats: \(deck.statsText)")

        deck.swipe(.right)
        XCTAssertTrue(deck.waitForReviewed(2), "Stats: \(deck.statsText)")
        XCTAssertEqual(deck.bin.label, "+1", "A keep changed the bin")

        deck.swipe(.up)
        XCTAssertTrue(deck.storeTutorial.waitForExistence(timeout: 5), "The store tutorial didn't show")
        XCTAssertTrue(deck.storeTutorial.waitForNonExistence(timeout: 10), "The store tutorial didn't close itself")
        XCTAssertTrue(deck.waitForReviewed(3), "Stats: \(deck.statsText)")

        XCTAssertTrue(deck.waitUntilReady(timeout: 5))
        deck.swipe(.up)
        XCTAssertFalse(deck.storeTutorial.waitForExistence(timeout: 3), "The store tutorial showed twice")
        XCTAssertTrue(deck.waitForReviewed(4), "Stats: \(deck.statsText)")
        XCTAssertEqual(deck.bin.label, "+1")
    }
}
