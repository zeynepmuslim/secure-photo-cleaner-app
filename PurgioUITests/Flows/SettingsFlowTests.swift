//
//  SettingsFlowTests.swift
//  PurgioUITests
//
//  Skip iCloud Photos only shows while internet access is off.
//

import XCTest

final class SettingsFlowTests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testInternetAccessHidesSkipICloud() throws {
        let app = PurgioApp.launch()
        PurgioApp.select(.settings, in: app)
        let settings = SettingsScreen(app: app)

        XCTAssertTrue(settings.internetSwitch.waitForExistence(timeout: 10))
        XCTAssertEqual(settings.internetSwitch.value as? String, "0", "Internet access should start off")
        XCTAssertTrue(settings.skipICloudSwitch.exists, "Skip iCloud should show while internet is off")

        settings.internetSwitch.tap()
        XCTAssertTrue(settings.internetSwitch.waitForLabel("value == %@", "1", timeout: 3))
        XCTAssertTrue(settings.skipICloudSwitch.waitForNonExistence(timeout: 3), "Skip iCloud stayed visible")

        settings.internetSwitch.tap()
        XCTAssertTrue(settings.internetSwitch.waitForLabel("value == %@", "0", timeout: 3))
        XCTAssertTrue(settings.skipICloudSwitch.waitForExistence(timeout: 3), "Skip iCloud didn't come back")
    }
}
