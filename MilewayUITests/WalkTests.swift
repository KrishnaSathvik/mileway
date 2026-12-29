import XCTest

/// Goes through the app the way a new person would.
@MainActor final class WalkTests: XCTestCase {
    private func start(_ more: [String] = []) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-mwReset", "YES", "-AppleLanguages", "(en-US)", "-AppleLocale", "en_US"] + more
        app.launch()
        return app
    }

    func testOpens() {
        let app = start()
        XCTAssert(app.buttons["search"].waitForExistence(timeout: 20))
        XCTAssert(app.buttons["follow"].exists)
    }
}
