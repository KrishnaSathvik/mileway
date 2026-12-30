import XCTest

/// Speed, a very long visit, and an update over saved things. Runs only when scripts/audit.sh asks for it.
@MainActor final class AuditTests: XCTestCase {
    private var given: [String: String] { ProcessInfo.processInfo.environment }

    /// The first launch begins with the welcome.
    private func begin(_ app: XCUIApplication) { if app.buttons["start"].waitForExistence(timeout: 40) { app.buttons["start"].tap() } }

    /// How long the app takes to open.
    func testOpeningTime() throws {
        guard given["AUDIT_PACE"] != nil else { throw XCTSkip("Only on request") }
        measure(metrics: [XCTApplicationLaunchMetric()]) { XCUIApplication().launch() }
    }

    /// A long visit without a restart. The script watches how much memory the app holds meanwhile.
    func testLongVisit() throws {
        guard given["AUDIT_PACE"] != nil else { throw XCTSkip("Only on request") }
        let app = XCUIApplication()
        app.launchArguments = ["-mwReset", "YES"]
        app.launch()
        begin(app)
        XCTAssert(app.buttons["tab-discover"].waitForExistence(timeout: 30))
        app.buttons["tab-discover"].tap()
        for _ in 0..<4 where !app.buttons["another"].firstMatch.isHittable { app.swipeUp(velocity: .slow) }
        for n in 0..<24 {
            if n % 6 == 0 { print("Typed: visit \(n)") }
            app.buttons["another"].firstMatch.tap()
            app.buttons["open-surprise"].firstMatch.tap()
            for part in ["part-geography", "part-connections"] {
                let b = app.buttons[part].firstMatch
                if b.waitForExistence(timeout: 10), b.isHittable { b.tap(); usleep(400_000) }
            }
            app.buttons["back"].firstMatch.tap()
            XCTAssert(app.buttons["another"].firstMatch.waitForExistence(timeout: 10))
        }
        app.buttons["tab-atlas"].tap()
        app.buttons["follow"].firstMatch.tap()
        XCTAssert(app.buttons["speed"].waitForExistence(timeout: 30))
        for _ in 0..<3 { app.buttons["speed"].tap() }
        sleep(45)
        app.buttons["close-follow"].tap()
        sleep(20)
        XCTAssertEqual(app.state, .runningForeground)
    }

    /// The drive alone, fast, from a fresh start. Tells a fault of the drive from one of a long visit.
    func testLongDrive() throws {
        guard given["AUDIT_PACE"] != nil else { throw XCTSkip("Only on request") }
        let app = XCUIApplication()
        app.launchArguments = ["-mwReset", "YES"]
        app.launch()
        begin(app)
        XCTAssert(app.buttons["follow"].firstMatch.waitForExistence(timeout: 30))
        app.buttons["follow"].firstMatch.tap()
        XCTAssert(app.buttons["speed"].waitForExistence(timeout: 30))
        for _ in 0..<3 { app.buttons["speed"].tap() }
        for n in 1...6 { sleep(15); print("Typed: drive \(n * 15) s, \(app.state == .runningForeground ? "open" : "CLOSED")") }
        XCTAssertEqual(app.state, .runningForeground)
    }

    /// Leaves things behind, for the next test to find after an update of the app.
    func testLeaveThings() throws {
        guard given["AUDIT_PACE"] != nil else { throw XCTSkip("Only on request") }
        let app = XCUIApplication()
        app.launchArguments = ["-mwReset", "YES"]
        app.launch()
        begin(app)
        if app.buttons["close-hint"].waitForExistence(timeout: 30) { app.buttons["close-hint"].tap() }
        app.buttons["details"].firstMatch.tap()
        XCTAssert(app.buttons["save"].firstMatch.waitForExistence(timeout: 20))
        app.buttons["save"].firstMatch.tap()
        app.buttons["back"].firstMatch.tap()
        app.buttons["tab-saved"].tap()
        app.buttons["new-list"].firstMatch.tap()
        let name = app.alerts.textFields.firstMatch
        XCTAssert(name.waitForExistence(timeout: 10))
        name.typeText("Summer trip")
        app.alerts.buttons["Create"].tap()
        XCTAssert(app.staticTexts["Summer trip"].firstMatch.waitForExistence(timeout: 10))
    }
    func testThingsAreStillThere() throws {
        guard given["AUDIT_PACE"] != nil else { throw XCTSkip("Only on request") }
        let app = XCUIApplication()
        app.launch()
        app.buttons["tab-saved"].tap()
        XCTAssert(app.staticTexts["Summer trip"].firstMatch.waitForExistence(timeout: 20), "The list is gone")
        XCTAssertFalse(app.staticTexts["Nothing saved yet"].exists, "The saved road is gone")
        XCTAssertFalse(app.staticTexts["band-hint"].exists)
    }
}
