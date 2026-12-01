import XCTest

final class CompendiumUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-bot.localOnly", "YES", "-bot.onboardingComplete", "YES", "-bot.skipQuestionnaire", "YES", "-bot.freshBoard"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        // Past 18:00 the app deliberately flips to wind-down.
        if app.buttons["Back to the day"].waitForExistence(timeout: 3) {
            app.buttons["Back to the day"].tap()
            XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 10))
        }
        return app
    }

    func testDayHomeRenders() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["Make this day yours"].exists)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Morning.'")).element(boundBy: 0).exists)
    }

    func testOpeningZoneByAccessibilityTap() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))
        let card = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Morning.'")).element(boundBy: 0)
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        card.tap()
        XCTAssertTrue(app.staticTexts["WAKE TIME"].waitForExistence(timeout: 5))
        app.descendants(matching: .any)["zone-back"].tap()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))
    }

    /// Tapping a deck card opens the centred preview, which can be dismissed.
    func testDeckCardOpensPreview() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))
        let deckCard = app.buttons.matching(NSPredicate(format: "label ENDSWITH 'Preview.'")).element(boundBy: 0)
        XCTAssertTrue(deckCard.waitForExistence(timeout: 8))
        deckCard.tap()
        XCTAssertTrue(app.descendants(matching: .any)["preview-not-now"].waitForExistence(timeout: 10))
        app.descendants(matching: .any)["preview-not-now"].tap()
        XCTAssertTrue(deckCard.waitForExistence(timeout: 5))
    }

    /// A board card can be long-pressed to lift it.
    func testLongPressLiftsBoardCard() {
        let app = XCUIApplication()
        app.launchArguments = ["-bot.localOnly", "YES", "-bot.onboardingComplete", "YES", "-bot.skipQuestionnaire", "YES", "-bot.freshBoard", "-bot.seedChosen"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        if app.buttons["Back to the day"].waitForExistence(timeout: 3) {
            app.buttons["Back to the day"].tap()
        }
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))

        // The test hook seeds one chosen card (study) on the board.
        let card = app.descendants(matching: .any)["board-card-study"]
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        card.press(forDuration: 0.6)
        XCTAssertTrue(app.descendants(matching: .any)["floating-card-study"].waitForExistence(timeout: 5))
    }
}

extension XCUIApplication {
    func tapCoordinate(_ point: CGPoint) {
        let normalized = coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        normalized.withOffset(CGVector(dx: point.x, dy: point.y)).tap()
    }
}