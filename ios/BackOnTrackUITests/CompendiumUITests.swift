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
        let app = launch()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))

        var target: XCUIElement?
        for id in ["study", "focus", "communications", "addiction", "recreation"] {
            let candidate = app.descendants(matching: .any)["board-card-" + id]
            if candidate.waitForExistence(timeout: 2) { target = candidate; break }
        }
        if target == nil {
            // Load a card from the deck first.
            let deckCard = app.buttons.matching(NSPredicate(format: "label ENDSWITH 'Preview.'")).element(boundBy: 0)
            XCTAssertTrue(deckCard.waitForExistence(timeout: 8))
            deckCard.tap()
            let bring = app.buttons.matching(NSPredicate(format: "label == 'Bring it into the day' OR label CONTAINS 'Bring it into the day'")).element(boundBy: 0)
            XCTAssertTrue(bring.waitForExistence(timeout: 10))
            bring.tap()
            Thread.sleep(forTimeInterval: 0.8)
            for id in ["addiction", "study", "focus", "communications", "recreation"] {
                let candidate = app.descendants(matching: .any)["board-card-" + id]
                if candidate.waitForExistence(timeout: 4) { target = candidate; break }
            }
        }
        guard let card = target else {
            XCTFail("No draggable card on the board")
            return
        }
        let cardID = card.identifier.replacingOccurrences(of: "board-card-", with: "")
        card.press(forDuration: 0.6)
        XCTAssertTrue(app.descendants(matching: .any)["floating-card-" + cardID].waitForExistence(timeout: 5))
    }
}

extension XCUIApplication {
    func tapCoordinate(_ point: CGPoint) {
        let normalized = coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        normalized.withOffset(CGVector(dx: point.x, dy: point.y)).tap()
    }
}