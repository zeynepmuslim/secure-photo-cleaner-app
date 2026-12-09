//
//  DeleteBinFlowTests.swift
//  PurgioUITests
//
//  Remove takes an item out of the bin; Delete All really deletes. Both start in October 2025, and the bin is empty at
//  launch (`-uiTesting`), so Delete All removes exactly the one photo the test swiped: one per run (re-seed with
//  Scripts/seed-simulator-photos.sh <udid> --fodder when October runs low).
//

import XCTest

final class DeleteBinFlowTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// Swipes one October photo into the bin and opens the bin from the deck.
    private func openBinWithOnePhoto(_ app: XCUIApplication) throws -> DeleteBinScreen {
        let deck = try MonthsListScreen(app: app).openMonth(Fixtures.october).openAllPhotos()
        deck.swipe(.left)
        XCTAssertTrue(deck.bin.waitForLabel("label == %@", "+1"), "Bin label: \(deck.bin.label)")
        deck.bin.tap()

        let bin = DeleteBinScreen(app: app)
        XCTAssertTrue(bin.grid.waitForExistence(timeout: 10), "The bin didn't open")
        XCTAssertTrue(bin.grid.cells.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(bin.grid.cells.count, 1)
        return bin
    }

    func testRemoveTakesThePhotoOutOfTheBin() throws {
        let app = PurgioApp.launch()
        let bin = try openBinWithOnePhoto(app)

        bin.editButton.tap()
        bin.grid.cells.firstMatch.tap()
        XCTAssertTrue(bin.removeButton.waitForHittable(timeout: 5))
        XCTAssertTrue(bin.removeButton.isEnabled)
        bin.removeButton.tap()

        let confirm = app.alerts.buttons["Remove"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "No remove confirmation")
        confirm.tap()

        XCTAssertTrue(bin.primaryAction.waitForExistence(timeout: 10), "The empty bin state didn't show")
        XCTAssertTrue(bin.grid.cells.firstMatch.waitForNonExistence(timeout: 5), "The photo is still in the bin")

        // The empty bin suppresses the floating bin, so it doesn't cover the empty state's primary button
        XCTAssertTrue(bin.bin.waitForNonExistence(timeout: 3), "The floating bin still shows: \(bin.bin.label)")
        XCTAssertTrue(bin.primaryAction.isHittable, "The empty state's primary button is covered")
    }

    func testDeleteAllDeletesAndShowsCleanedUp() throws {
        let app = PurgioApp.launch()
        let bin = try openBinWithOnePhoto(app)

        XCTAssertTrue(bin.bin.waitForLabel("label == %@", "Delete All"), "Bin label: \(bin.bin.label)")
        bin.bin.tap()

        let confirm = app.alerts.buttons["Delete"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5), "No delete confirmation")
        confirm.tap()

        XCTAssertTrue(confirmSystemDeletion(app), "The system deletion prompt never showed")

        XCTAssertTrue(app.staticTexts["All Cleaned Up!"].waitForExistence(timeout: 15),
                      "The cleaned-up state didn't show")
        XCTAssertEqual(bin.secondaryAction.label, "Done")
        bin.secondaryAction.tap()
        XCTAssertTrue(bin.grid.waitForNonExistence(timeout: 5), "Done didn't leave the bin")
    }

    /// PhotoKit asks "Allow … to delete this photo?" itself. Depending on the OS it's in the app's alerts or
    /// SpringBoard's, so look in both.
    private func confirmSystemDeletion(_ app: XCUIApplication) -> Bool {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let deadline = Date().addingTimeInterval(15)
        while Date() < deadline {
            for alerts in [springboard.alerts, app.alerts] {
                let button = alerts.buttons["Delete"]
                if button.exists, button.isHittable {
                    button.tap()
                    return true
                }
            }
            Thread.sleep(forTimeInterval: 0.3)
        }
        return false
    }
}
