//
//  UndoHistoryFlowTests.swift
//  PurgioUITests
//
//  Undo takes the last swipe back; the history sheet changes an action's type.
//

import XCTest

final class UndoHistoryFlowTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testUndoThenChangeTypeInHistory() throws {
        let app = PurgioApp.launch()
        let deck = try MonthsListScreen(app: app).openMonth(Fixtures.november).openAllPhotos()

        deck.swipe(.left)
        deck.swipe(.right)
        XCTAssertTrue(deck.waitForReviewed(2), "Stats: \(deck.statsText)")

        XCTAssertTrue(deck.undoButton.isEnabled)
        deck.undoButton.tap()
        XCTAssertTrue(deck.waitForReviewed(1), "Undo didn't take the keep back. Stats: \(deck.statsText)")
        XCTAssertEqual(deck.bin.label, "+1", "Undoing the keep changed the bin")

        deck.historyButton.tap()
        let history = UndoHistoryScreen(app: app)
        XCTAssertTrue(history.table.waitForExistence(timeout: 5), "The history sheet didn't open")
        XCTAssertEqual(history.rows.count, 1, "Only the delete should be left")
        let row = history.rows.element(boundBy: 0)
        XCTAssertTrue(row.staticTexts["Marked for Deletion"].exists)

        row.tap()
        let keep = history.detailButton("keep")
        XCTAssertTrue(keep.waitForHittable(timeout: 5), "The detail sheet didn't open")
        XCTAssertFalse(history.detailButton("delete").isEnabled, "The current type should be locked")
        keep.tap()

        XCTAssertTrue(keep.waitForNonExistence(timeout: 5), "The detail sheet didn't close")
        XCTAssertTrue(history.rows.element(boundBy: 0).staticTexts["Kept"].waitForExistence(timeout: 5),
                      "The row didn't change to Kept")
    }
}
