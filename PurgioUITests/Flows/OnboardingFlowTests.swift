//
//  OnboardingFlowTests.swift
//  PurgioUITests
//
//  First launch: onboarding shows, Got It closes it and Home is usable (photo access is already granted by the seed).
//

import XCTest

final class OnboardingFlowTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testGotItClosesOnboardingAndShowsHome() throws {
        let app = PurgioApp.launch(showsOnboarding: true)

        let gotIt = app.buttons["onboarding.gotIt"]
        XCTAssertTrue(gotIt.waitForHittable(timeout: 10), "Onboarding didn't show")
        gotIt.tap()

        XCTAssertTrue(gotIt.waitForNonExistence(timeout: 5), "Onboarding didn't close")
        XCTAssertFalse(app.buttons["askPermission.allow"].waitForExistence(timeout: 2),
                       "The photo access sheet showed although access is granted")
        let home = PurgioApp.tabButton(.home, in: app)
        XCTAssertTrue(home.isSelected)
        XCTAssertTrue(home.isHittable, "Something still covers the tabs")
    }
}
