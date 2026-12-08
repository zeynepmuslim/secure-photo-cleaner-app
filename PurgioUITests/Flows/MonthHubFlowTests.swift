//
//  MonthHubFlowTests.swift
//  PurgioUITests
//
//  Photos → month → hub: the cards, Continue and the bin in its slot, then All Photos opens the deck.
//

import XCTest

final class MonthHubFlowTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testHubShowsCardsAndOpensAllPhotos() throws {
        let app = PurgioApp.launch()
        let hub = try MonthsListScreen(app: app).openMonth(Fixtures.november)

        for filter in ["similar", "largeFiles", "eyesClosed", "screenshots", "allContent"] {
            XCTAssertTrue(hub.card(filter).exists, "Missing filter card \(filter)")
        }
        XCTAssertTrue(hub.continueButton.isHittable)
        XCTAssertEqual(hub.continueButton.label, "Continue")

        hub.openAllPhotos()
    }

    /// The global bin moves into the hub's bottom row: on Continue's baseline, after it, as tall as it.
    /// Checked by frames so it holds on every device and display.
    func testBinSitsInTheBottomRowSlot() throws {
        let app = PurgioApp.launch()
        let hub = try MonthsListScreen(app: app).openMonth(Fixtures.november)
        let bin = app.buttons["floatingBinButton"]
        XCTAssertTrue(bin.waitForHittable(timeout: 5), "The bin isn't shown on the hub")

        // The bin springs into its slot; give it a moment before reading frames.
        Thread.sleep(forTimeInterval: 0.6)
        let pill = hub.continueButton.frame
        let slot = bin.frame
        XCTAssertEqual(slot.maxY, pill.maxY, accuracy: 1, "The bin isn't on Continue's baseline: \(slot) vs \(pill)")
        XCTAssertEqual(slot.height, pill.height, accuracy: 1, "The bin isn't as tall as Continue")
        XCTAssertGreaterThanOrEqual(slot.minX, pill.maxX - 1, "The bin overlaps Continue")
        XCTAssertLessThanOrEqual(slot.maxX, app.windows.firstMatch.frame.maxX)
    }
}
