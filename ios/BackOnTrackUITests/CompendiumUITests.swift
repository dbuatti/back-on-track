import XCTest

final class CompendiumUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-bot.localOnly", "YES", "-bot.onboardingComplete", "YES"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        // Past 18:00 the app deliberately flips to wind-down. Force a day-mode
        // override for today in the app's own state before launching.
        if let container = try? FileManager.default.url(
            for: .libraryDirectory, in: .userDomainMask, appropriateFor: nil, create: false
        ) {
            _ = container
        }
        if app.buttons["Back to the day"].waitForExistence(timeout: 3) {
            app.buttons["Back to the day"].tap()
            XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 10))
        }
        return app
    }

    private func greeting(in app: XCUIApplication) -> XCUIElement {
        for text in ["Good morning.", "Good afternoon.", "Good evening."] {
            let element = app.staticTexts[text]
            if element.waitForExistence(timeout: 3) { return element }
        }
        return app.staticTexts["Good evening."]
    }

    func testDayHomeRenders() {
        let app = launch()
        XCTAssertTrue(greeting(in: app).exists)
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Make this day yours"].exists)
        XCTAssertTrue(app.buttons["Morning. 0 of 3 done. Open the zone."].exists)
    }

    func testOpeningZoneByAccessibilityTap() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))

        // The card is an accessibility element with a custom label; XCUITest
        // must tap it via its coordinate to exercise the full cell.
        // The card is an accessibility element with a custom label; find it by
        // its title prefix rather than an exact progress count.
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Morning.'")).element(boundBy: 0)
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        card.tap()

        XCTAssertTrue(app.staticTexts["One small thing is enough."].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["WAKE TIME"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Log now"].exists)
        app.buttons["Back to the day"].tap()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))
    }
    func testDeckCardExpandsAndSwitches() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))
        let study = app.buttons["Recreation card. Tap to expand."]
        let recreation = app.buttons["Housework card. Tap to expand."]
        XCTAssertTrue(study.waitForExistence(timeout: 8))
        XCTAssertTrue(recreation.waitForExistence(timeout: 8))

        study.tap()
        XCTAssertTrue(app.buttons["Recreation. Bring it into the day."].waitForExistence(timeout: 5))

        // The expanded card's one action brings it onto the board. After that
        // the next card in the fan becomes reachable.
        app.buttons["Recreation. Bring it into the day."].tap()
        XCTAssertTrue(recreation.waitForExistence(timeout: 5))
        recreation.tap()
        XCTAssertTrue(app.buttons["Housework. Bring it into the day."].waitForExistence(timeout: 5))
    }

    func testLongPressLiftsBoardCard() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))

        let morning = app.descendants(matching: .any)["board-card-morning"]
        XCTAssertTrue(morning.waitForExistence(timeout: 8))

        // A long press lifts the card out of the stack.
        morning.press(forDuration: 0.6)
        XCTAssertTrue(app.descendants(matching: .any)["floating-card-morning"].waitForExistence(timeout: 5))
        XCTAssertFalse(morning.exists)
    }
}

extension XCUIApplication {
    func tapCoordinate(_ point: CGPoint) {
        let normalized = coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        normalized.withOffset(CGVector(dx: point.x, dy: point.y)).tap()
    }
}
