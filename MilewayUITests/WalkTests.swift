import XCTest

/// Goes through the app the way a new person would.
@MainActor final class WalkTests: XCTestCase {
    private func start(_ more: [String] = [], isNew: Bool = false) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-mwReset", "YES", "-AppleLanguages", "(en-US)", "-AppleLocale", "en_US"] + more
        app.launch()
        // Everyone sees the welcome first. The tests that go straight to a screen skip it.
        if !isNew, !more.contains("-mwOpen") { begin(app) }
        return app
    }
    private func begin(_ app: XCUIApplication, line: UInt = #line) {
        let b = app.buttons["start"].firstMatch
        XCTAssert(b.waitForExistence(timeout: 40), "The welcome is missing", line: line)
        b.tap()
        XCTAssert(b.waitForNonExistence(timeout: 10), "Start does not start", line: line)
    }
    private func tap(_ e: XCUIElement, _ name: String, in app: XCUIApplication, line: UInt = #line) {
        XCTAssert(e.waitForExistence(timeout: 20), "\(name) is missing", line: line)
        var tries = 0
        while !e.isHittable, tries < 8 { app.swipeUp(velocity: .slow); tries += 1 }
        e.tap()
    }
    /// The one that can be seen, when the same button is also on a page behind this one.
    private func button(_ id: String, _ app: XCUIApplication, line: UInt = #line) {
        let all = app.buttons.matching(identifier: id)
        XCTAssert(all.firstMatch.waitForExistence(timeout: 20), "\(id) is missing", line: line)
        let inside = app.frame.insetBy(dx: 4, dy: 4)
        func seen(_ e: XCUIElement) -> Bool { e.exists && inside.contains(CGPoint(x: e.frame.midX, y: e.frame.midY)) && e.isHittable }
        for turn in 0..<9 {
            if let e = all.allElementsBoundByIndex.first(where: seen) { e.tap(); return }
            // The parts of a road sit in a row that slides sideways. Everything else is further down.
            if id.hasPrefix("part-") {
                let parts = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'part-'")).allElementsBoundByIndex
                guard let y = parts.first(where: seen)?.frame.midY else { sleep(1); continue }
                func spot(_ x: CGFloat) -> XCUICoordinate { app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: app.frame.width * x, dy: y)) }
                let left = turn < 4
                spot(left ? 0.8 : 0.2).press(forDuration: 0.05, thenDragTo: spot(left ? 0.25 : 0.75))
            } else { app.swipeUp(velocity: .slow) }
        }
        XCTFail("\(id) can't be reached", line: line)
    }
    private func see(_ text: String, _ app: XCUIApplication, line: UInt = #line) {
        let e = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", text)).firstMatch
        if e.waitForExistence(timeout: 20) { return }
        XCTFail("\u{201C}\(text)\u{201D} is not on the screen. It shows: " + app.staticTexts.allElementsBoundByIndex.prefix(24).map(\.label).joined(separator: " | "), line: line)
    }

    /// The first launch says what the app is and what to try. After Start it is gone for good, but Settings brings it back.
    func testWelcome() {
        let app = start(isNew: true)
        see("Explore every major US highway", app)
        for t in ["See where any highway goes", "Ride along in 3D", "Find out what road you"] { see(t, app) }
        let behind = app.buttons["follow"].firstMatch
        XCTAssertFalse(behind.exists && behind.isHittable, "The map must wait behind the welcome")
        begin(app)
        // The first road is always the same, and what can be done with it has a name.
        see("Interstate 70", app)
        see("Try this one first", app)
        for word in ["What road am I on?", "Map view", "Settings", "Compare", "Save", "Share", "Ride along in 3D", "See details"] {
            XCTAssert(app.buttons[word].firstMatch.waitForExistence(timeout: 10), "\(word) has no name on the map")
        }
        XCTAssertEqual(app.alerts.count, 0, "Nothing is asked on the first day")
        app.terminate()
        app.launchArguments.removeAll { $0 == "-mwReset" || $0 == "YES" }
        app.launch()
        XCTAssert(app.buttons["follow"].waitForExistence(timeout: 30))
        XCTAssertFalse(app.buttons["start"].exists, "The welcome came back")
        button("settings", app)
        button("what-it-does", app)
        see("Explore every major US highway", app)
        button("start", app)
        button("close", app)
        XCTAssert(app.buttons["follow"].waitForExistence(timeout: 10))
    }

    /// Map, a ride, stop, places, close, and the road's own page with all five parts.
    func testMapAndRoad() {
        let app = start()
        XCTAssert(app.buttons["search"].waitForExistence(timeout: 30))
        button("follow", app)
        XCTAssert(app.buttons["play"].waitForExistence(timeout: 30))
        button("close-ride-hint", app)
        XCTAssert(app.staticTexts["ride-hint"].waitForNonExistence(timeout: 10))
        sleep(4)
        button("play", app)
        button("flat", app)
        sleep(1)
        button("next-stop", app)
        button("jump", app)
        see("Cities and sights", app)
        button("close", app)
        button("close-follow", app)
        button("details", app)
        XCTAssert(app.buttons["part-overview"].waitForExistence(timeout: 20))
        // All five parts are on the screen at once, side by side.
        for part in ["overview", "journey", "geography", "connections", "history"] {
            let f = app.buttons["part-" + part].firstMatch.frame
            XCTAssert(f.minX >= 0 && f.maxX <= app.frame.width + 1, "\(part) hangs over the edge: \(f)")
        }
        for part in ["geography", "connections", "history", "overview"] { button("part-" + part, app) }
        button("save", app)
        button("part-journey", app)
        // The sights are among the stops, and each can be saved.
        tap(app.buttons["Sights"].firstMatch, "sights", in: app)
        button("as-list", app)
        let mark = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Save '")).firstMatch
        XCTAssert(mark.waitForExistence(timeout: 20))
        let sight = String(mark.label.dropFirst(5))
        mark.tap()
        button("as-map", app)
        button("back", app)
        button("tab-saved", app)
        see("Interstate 70", app)
        tap(app.staticTexts[sight].firstMatch, sight, in: app)
        XCTAssert(app.buttons["as-map"].waitForExistence(timeout: 20), "A saved sight opens the list it is in")
    }

    /// The card under the map names a road that can be seen there, and is gone where there is none.
    func testCardFitsTheMap() {
        var app = start(["-mwOpen", "map", "-mwAt", "W105,39.75,9.2"])
        let card = app.buttons["open-panel"]
        XCTAssert(card.waitForExistence(timeout: 30))
        // The day decides which road the Atlas opens with, so any Interstate of Denver is right.
        let isRight = NSPredicate(format: "label CONTAINS 'Interstate 70' OR label CONTAINS 'Interstate 25' OR label CONTAINS 'Interstate 76'")
        XCTAssertEqual(XCTWaiter().wait(for: [expectation(for: isRight, evaluatedWith: card)], timeout: 20), .completed, "The card says \(card.label)")
        card.tap()
        XCTAssert(app.buttons["follow"].waitForExistence(timeout: 10))
        app.terminate()

        // By hand: far out to sea, where it must stay, and back.
        app = start()
        XCTAssert(app.buttons["follow"].waitForExistence(timeout: 30))
        sleep(2)
        func drag(_ from: CGFloat, _ to: CGFloat) {
            let y = 0.3
            app.coordinate(withNormalizedOffset: CGVector(dx: from, dy: y)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: to, dy: y)), withVelocity: .slow, thenHoldForDuration: 0.2)
            sleep(1)
        }
        drag(0.9, 0.15)
        XCTAssertFalse(app.buttons["follow"].exists, "Moving the map folds the panel away")
        drag(0.9, 0.15); drag(0.9, 0.15)
        XCTAssert(app.buttons["open-panel"].waitForNonExistence(timeout: 10), "There is no highway at sea")
        sleep(3)
        XCTAssertFalse(app.buttons["open-panel"].exists, "The map stays where it was put")
        XCTAssert(app.buttons["layers"].isHittable && app.buttons["here"].isHittable)
        drag(0.15, 0.9); drag(0.15, 0.9); drag(0.15, 0.9)
        XCTAssert(app.buttons["open-panel"].waitForExistence(timeout: 10))
        button("open-panel", app)
        XCTAssert(app.buttons["follow"].waitForExistence(timeout: 10))
    }

    /// A button can be tapped. A slow Mac needs a moment before the first screen has settled.
    private func reach(_ id: String, _ app: XCUIApplication, line: UInt = #line) {
        let b = app.buttons[id].firstMatch, end = Date.now.addingTimeInterval(20)
        while !(b.exists && b.isHittable), Date.now < end { usleep(500_000) }
        XCTAssert(b.exists && b.isHittable, "\(id) \(b.exists ? "\(b.frame)" : "is missing") in \(app.frame)", line: line)
    }

    /// The hint about the road shows on the first launch, and never again once the road was used or the hint closed.
    func testHintShowsOnce() {
        var app = start()
        let hint = app.staticTexts["band-hint"], band = app.descendants(matching: .any)["band"]
        XCTAssert(hint.waitForExistence(timeout: 30))
        for id in ["follow", "details", "layers", "here", "search", "credit"] { reach(id, app) }
        XCTAssert(hint.frame.maxY <= band.frame.minY + 4, "The hint must not lie on the road")
        let before = band.value as? String
        band.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.4)).press(forDuration: 0.05, thenDragTo: band.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.4)))
        XCTAssert(hint.waitForNonExistence(timeout: 10))
        XCTAssertNotEqual(band.value as? String, before)
        app.terminate()
        app.launchArguments.removeAll { $0 == "-mwReset" || $0 == "YES" }
        app.launch()
        XCTAssert(app.buttons["follow"].waitForExistence(timeout: 30))
        sleep(2)
        XCTAssertFalse(app.staticTexts["band-hint"].exists, "The hint came back")
        app.terminate()

        app = start()
        button("close-hint", app)
        XCTAssert(app.staticTexts["band-hint"].waitForNonExistence(timeout: 10))
        XCTAssert(app.buttons["follow"].isHittable)
    }

    /// Numbers, names, two cities, and nonsense.
    func testSearch() {
        let app = start()
        button("search", app)
        let field = app.textFields["search-field"]
        XCTAssert(field.waitForExistence(timeout: 10))
        field.tap(); field.typeText("470")
        see("roads use this number", app)
        see("Highlands Ranch, Colorado", app)
        app.buttons["Clear"].firstMatch.tap()
        field.typeText("Denver to Kansas City")
        tap(app.staticTexts["Denver to Kansas City"].firstMatch, "two cities", in: app)
        see("One road all the way", app)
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
        button("tile-States", app)
        see("Colorado", app)
        button("back", app)
        button("tile-Road collections", app)
        button("collection-rockies", app)
        see("Interstate 70", app)
        button("back", app)
        button("back", app)
        button("tile-Records", app)
        see("Interstate 90", app)
        button("back", app)
        button("tile-Cities", app)
        tap(app.staticTexts["Denver"].firstMatch, "Denver", in: app)
        button("explain", app)
        see("Road 1 of", app)
        button("next-road", app)
        see("Road 2 of", app)
        button("done", app)
        button("back", app)
        button("back", app)
        button("tile-Road numbers", app)
        button("lesson-even", app)
        for _ in 0..<11 { button("next-lesson", app) }
        see("break the rules", app)
        button("back", app)
        button("back", app)
        button("tile-Road signs", app)
        button("sign-town", app)
        see("A large place further along", app)
        button("back", app)
        button("another", app)
        button("open-surprise", app)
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
        app.alerts.buttons["Create"].tap()
        see("This list is empty", app)
        button("add-roads", app)
        button("pick-US-50", app)
        button("pick-route-66", app)
        button("close", app)
        see("2 roads", app)
        button("back", app)
        button("passport", app)
        button("mark-driven", app)
        XCTAssert(app.buttons["done-marking"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label == 'Done'")).count, 1, "One way out of marking is enough")
        button("stamp-I-5", app)
        see("1", app)
        button("done-marking", app)
        XCTAssert(app.buttons["mark-driven"].waitForExistence(timeout: 10))
        button("stamp-I-5", app)
        button("share", app)
        let poster = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Make a poster'")).firstMatch
        XCTAssert(poster.waitForExistence(timeout: 20), "poster is missing among " + app.buttons.allElementsBoundByIndex.prefix(40).map(\.label).joined(separator: ", "))
        poster.tap()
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
        see("here is the flat map", app)
        button("close-follow", app)
        button("details", app)
        button("part-history", app)
    }

    /// The largest text size must not hide the main actions.
    func testLargeText() {
        let app = start(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        XCTAssert(app.buttons["close-hint"].waitForExistence(timeout: 30))
        reach("here", app)
        // The hint has room at the largest letters too.
        for id in ["close-hint", "layers"] { reach(id, app) }
        button("details", app)
        button("part-history", app)
        button("back", app)
        for t in ["discover", "compare", "saved", "atlas"] { button("tab-" + t, app) }
        button("follow", app)
        XCTAssert(app.buttons["close-follow"].waitForExistence(timeout: 30))
    }
}
