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
    private func tap(_ e: XCUIElement, _ name: String, in app: XCUIApplication, line: UInt = #line) {
        XCTAssert(e.waitForExistence(timeout: 20), "\(name) is missing", line: line)
        var tries = 0
        while !e.isHittable, tries < 8 { app.swipeUp(velocity: .slow); tries += 1 }
        e.tap()
    }
    private func button(_ id: String, _ app: XCUIApplication, line: UInt = #line) { tap(app.buttons[id].firstMatch, id, in: app, line: line) }
    private func see(_ text: String, _ app: XCUIApplication, line: UInt = #line) {
        let e = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
        XCTAssert(e.waitForExistence(timeout: 20), "\u{201C}\(text)\u{201D} is not on the screen", line: line)
    }

    /// Map, follow a road, stop, jump, close, and the road's own page with all six parts.
    func testMapAndRoad() {
        let app = start()
        XCTAssert(app.buttons["search"].waitForExistence(timeout: 30))
        button("follow", app)
        XCTAssert(app.buttons["play"].waitForExistence(timeout: 30))
        sleep(4)
        button("play", app)
        button("flat", app)
        sleep(1)
        button("next-stop", app)
        button("close-follow", app)
        button("details", app)
        for part in ["geography", "connections", "sights", "history", "overview"] { button("part-" + part, app) }
        button("save", app)
        button("part-journey", app)
        sleep(2)
        button("back", app)
        button("tab-saved", app)
        see("Interstate", app)
    }

    /// Numbers, names, two cities, and nonsense.
    func testSearch() {
        let app = start()
        button("search", app)
        let field = app.textFields["search-field"]
        XCTAssert(field.waitForExistence(timeout: 10))
        field.tap(); field.typeText("470")
        see("roads use this number", app)
        see("Denver, Colorado", app)
        app.buttons["Clear"].firstMatch.tap()
        field.typeText("Denver to Kansas City")
        tap(app.staticTexts["Denver to Kansas City"].firstMatch, "two cities", in: app)
        see("I-70", app)
        button("back", app)
        button("search", app)
        field.tap(); field.typeText("qqqzzz")
        see("Nothing found", app)
        button("close-search", app)
        XCTAssert(app.buttons["layers"].waitForExistence(timeout: 10))
    }

    func testDiscover() {
        let app = start()
        button("tab-discover", app)
        button("another", app)
        button("open-surprise", app)
        button("back", app)
        tap(app.staticTexts["Denver"].firstMatch, "Denver", in: app)
        button("explain", app)
        see("Road 1 of", app)
        button("next-road", app)
        see("Road 2 of", app)
        button("done", app)
        button("back", app)
        tap(app.staticTexts["How road numbers work"].firstMatch, "lessons", in: app)
        button("lesson-even", app)
        for _ in 0..<11 { button("next-lesson", app) }
        see("break the rules", app)
        button("back", app)
        button("back", app)
        tap(app.staticTexts["Signs and what they mean"].firstMatch, "signs", in: app)
        button("sign-town", app)
        see("A large place further along", app)
        button("back", app)
        tap(app.staticTexts["How the highways were built"].firstMatch, "time", in: app)
        button("later", app)
        see("The red and blue sign", app)
    }

    func testCompare() {
        let app = start()
        button("tab-compare", app)
        button("add-0", app)
        let field = app.textFields["picker-field"]
        XCTAssert(field.waitForExistence(timeout: 10))
        field.tap(); field.typeText("90")
        button("pick-I-90", app)
        button("add-1", app)
        XCTAssert(field.waitForExistence(timeout: 10))
        field.tap(); field.typeText("us 20")
        button("pick-US-20", app)
        see("longer than", app)
        button("add-third", app)
        button("pick-I-80", app)
        see("Side by side", app)
        button("start-over", app)
        button("add-0", app)
        button("close", app)
    }

    func testSavedListPassportPosterSettings() {
        let app = start()
        button("tab-saved", app)
        see("Nothing saved yet", app)
        button("new-list", app)
        let name = app.alerts.textFields.firstMatch
        XCTAssert(name.waitForExistence(timeout: 10))
        name.typeText("Summer trip")
        app.alerts.buttons["Make it"].tap()
        see("This list is empty", app)
        button("add-roads", app)
        button("pick-US-50", app)
        button("pick-route-66", app)
        button("close", app)
        see("2 roads", app)
        button("back", app)
        button("passport", app)
        button("mark-driven", app)
        button("stamp-I-5", app)
        see("1", app)
        button("done-marking", app)
        button("stamp-I-5", app)
        button("share", app)
        tap(app.buttons["Make a poster"].firstMatch, "poster", in: app)
        XCTAssert(app.buttons["share-poster"].waitForExistence(timeout: 30))
        button("close", app)
        button("tab-saved", app)
        if !app.buttons["settings"].firstMatch.waitForExistence(timeout: 3) { button("tab-saved", app) }
        button("settings", app)
        tap(app.buttons["Kilometers and meters"].firstMatch, "kilometers", in: app)
        button("erase", app)
        app.buttons["Erase everything"].firstMatch.tap()
        button("close", app)
        see("Nothing saved yet", app)
    }

    /// No connection, and location turned off.
    func testWithoutConnectionOrLocation() {
        let app = start(["-mwOffline", "YES", "-mwDenied", "YES"])
        button("here", app)
        see("location", app)
        button("close", app)
        button("follow", app)
        XCTAssert(app.buttons["play"].waitForExistence(timeout: 30))
        button("close-follow", app)
        button("details", app)
        button("part-history", app)
    }

    /// The largest text size must not hide the main actions.
    func testLargeText() {
        let app = start(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        button("details", app)
        button("part-history", app)
        button("back", app)
        for t in ["discover", "compare", "saved", "atlas"] { button("tab-" + t, app) }
        button("follow", app)
        XCTAssert(app.buttons["close-follow"].waitForExistence(timeout: 30))
    }
}
