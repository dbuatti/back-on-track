import XCTest

final class CompendiumUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-bot.localOnly", "YES", "-bot.onboardingComplete", "YES"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        // Past 18:00 the app deliberately flips to wind-down. The test wants
        // the day compendium, so open Settings and pin the day if needed.
        if app.buttons["Back to the day"].waitForExistence(timeout: 3) {
            app.buttons["Back to the day"].tap()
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
        let card = app.buttons["Morning. 0 of 3 done. Open the zone."]
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        let center = CGPoint(x: card.frame.midX, y: card.frame.midY)
        app.tapCoordinate(center)

        XCTAssertTrue(app.staticTexts["One small thing is enough."].waitForExistence(timeout: 8))
        app.buttons["Back to the day"].tap()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))
    }
}

extension XCUIApplication {
    func tapCoordinate(_ point: CGPoint) {
        let normalized = coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        normalized.withOffset(CGVector(dx: point.x, dy: point.y)).tap()
    }
}
