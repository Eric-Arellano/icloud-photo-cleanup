import XCTest

final class LaunchTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @MainActor
    func testAboutShowsTheVersion() {
        let app = XCUIApplication.launchDemo()
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 10))

        app.menuItems["About PhotoCleanup"].click()

        let version = app.staticTexts["Version 0.1 (1)"]
        XCTAssertTrue(version.waitForExistence(timeout: 5))
    }
}
