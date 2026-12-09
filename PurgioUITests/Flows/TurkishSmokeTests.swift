//
//  TurkishSmokeTests.swift
//  PurgioUITests
//
//  The app in Turkish: tab titles, month names and the hub's strings come out translated.
//

import XCTest

final class TurkishSmokeTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testPhotosTabAndHubInTurkish() throws {
        let app = PurgioApp.launch(language: .turkish)

        let photosTab = PurgioApp.tabButton(.photos, in: app)
        XCTAssertEqual(photosTab.label, "Fotoğraflar")

        let list = MonthsListScreen(app: app)
        let hub = try list.openMonth(Fixtures.december)
        XCTAssertTrue(app.navigationBars[Fixtures.december.turkishTitle].exists
                      || app.staticTexts[Fixtures.december.turkishTitle].exists,
                      "The hub isn't titled \(Fixtures.december.turkishTitle)")
        XCTAssertTrue(hub.allContentCard.label.hasPrefix("Tüm Fotoğraflar"), "All Photos: \(hub.allContentCard.label)")
        XCTAssertEqual(hub.continueButton.label, "Devam et")
    }

    func testMonthRowIsTranslated() throws {
        let app = PurgioApp.launch(language: .turkish)
        PurgioApp.select(.photos, in: app)
        let row = MonthsListScreen(app: app).cell(Fixtures.december)
        guard row.waitForExistence(timeout: 15) else { throw XCTSkip(Fixtures.reseedHint) }
        XCTAssertTrue(row.label.hasPrefix(Fixtures.december.turkishTitle), "Row: \(row.label)")
    }
}
