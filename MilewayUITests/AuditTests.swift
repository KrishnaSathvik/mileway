import XCTest

/// Looks at far more than the walk does: every page from top to bottom. Runs only when a list of pages is handed in
/// (see scripts/audit.sh), and writes a picture of each screenful to a folder on the Mac.
@MainActor final class AuditTests: XCTestCase {
    private var given: [String: String] { ProcessInfo.processInfo.environment }

    func testEveryPage() throws {
        guard let list = given["AUDIT_LIST"], let out = given["AUDIT_OUT"], let text = try? String(contentsOfFile: list, encoding: .utf8) else { throw XCTSkip("No list of pages") }
        continueAfterFailure = true
        let more = (given["AUDIT_MORE"] ?? "").split(separator: " ").map(String.init), mark = given["AUDIT_MARK"] ?? ""
        // Slow Macs run into GitHub's time limit, and then nothing is left of the whole look.
        let end = Date.now.addingTimeInterval(60 * (Double(given["AUDIT_MINUTES"] ?? "") ?? 70))
        for line in text.split(separator: "\n") where !line.hasPrefix("#") {
            guard Date.now < end else { print("Typed: no time left for \(line)"); continue }
            let w = line.split(separator: " ").map(String.init)
            guard w.count > 2, let most = Int(w[1]) else { continue }
            let app = XCUIApplication()
            app.launchArguments = ["-mwReset", "YES", "-AppleLanguages", "(en-US)", "-AppleLocale", "en_US", "-mwOpen"] + w.dropFirst(2) + more
            app.launch()
            sleep(4)
            var last = Data()
            for n in 1...most {
                let shot = XCUIScreen.main.screenshot().pngRepresentation
                if shot == last { break }
                last = shot
                try? shot.write(to: URL(fileURLWithPath: "\(out)/\(w[0])-\(n)\(mark).png"))
                guard n < most else { break }
                let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.84)), to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.2))
                from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .default, thenHoldForDuration: 0.15)
                usleep(700_000)
            }
            if app.state != .runningForeground { XCTFail("\(w[0]) closed by itself") }
        }
    }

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
        XCTAssert(app.buttons["tab-discover"].waitForExistence(timeout: 30))
        app.buttons["tab-discover"].tap()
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
        app.alerts.buttons["Make it"].tap()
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
