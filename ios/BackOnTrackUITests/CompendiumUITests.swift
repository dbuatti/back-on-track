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
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Morning'")).element(boundBy: 0).waitForExistence(timeout: 5))
        app.descendants(matching: .any)["zone-back"].tap()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))
    }

    /// Tapping a deck card opens the centred preview, which can be dismissed.
    func testDeckCardOpensPreview() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))
        let deckCard = app.buttons.matching(NSPredicate(format: "label ENDSWITH 'Preview.'")).element(boundBy: 0)
        XCTAssertTrue(deckCard.waitForExistence(timeout: 8))
        for _ in 0..<3 where !deckCard.isHittable { app.swipeUp() }
        XCTAssertTrue(deckCard.isHittable)
        deckCard.tap()
        XCTAssertTrue(app.descendants(matching: .any)["preview-not-now"].waitForExistence(timeout: 10))
        app.descendants(matching: .any)["preview-not-now"].tap()
        XCTAssertTrue(deckCard.waitForExistence(timeout: 5))
    }

    /// Holding a deck card and dragging it onto the day brings it in.
    func testHoldDeckCardDragsOntoBoard() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))

        let deckCard = app.buttons.matching(NSPredicate(format: "label ENDSWITH 'Preview.'")).element(boundBy: 0)
        XCTAssertTrue(deckCard.waitForExistence(timeout: 8))
        for _ in 0..<3 where !deckCard.isHittable { app.swipeUp() }
        XCTAssertTrue(deckCard.isHittable)

        let identifier = deckCard.identifier
        XCTAssertTrue(identifier.hasPrefix("deck-card-"))
        let boardID = identifier.replacingOccurrences(of: "deck-card-", with: "board-card-")
        XCTAssertFalse(app.descendants(matching: .any)[boardID].exists)

        // The day's board sits above the deck.
        let target = app.windows.element(boundBy: 0)
            .coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.28))
        deckCard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.8, thenDragTo: target)

        XCTAssertTrue(app.descendants(matching: .any)[boardID].waitForExistence(timeout: 10))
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
        for _ in 0..<3 where !card.isHittable { app.swipeUp() }
        XCTAssertTrue(card.isHittable)
        // Long-press then a short drag: real users move the finger when
        // dragging a card, which is what lifts it into a drag.
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.5, thenDragTo: card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55)))
        XCTAssertTrue(app.descendants(matching: .any)["floating-card-study"].waitForExistence(timeout: 5))
    }

    /// A board card can be dragged back onto the deck.
    func testDragBoardCardToDeck() {
        let app = XCUIApplication()
        app.launchArguments = ["-bot.localOnly", "YES", "-bot.onboardingComplete", "YES", "-bot.skipQuestionnaire", "YES", "-bot.freshBoard", "-bot.seedChosen"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        if app.buttons["Back to the day"].waitForExistence(timeout: 3) {
            app.buttons["Back to the day"].tap()
        }
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))

        let card = app.descendants(matching: .any)["board-card-study"]
        for _ in 0..<3 where !card.isHittable { app.swipeUp() }
        XCTAssertTrue(card.isHittable)

        // Deck is below the board. Drag into the lower deck area.
        let deckTarget = app.windows.element(boundBy: 0)
            .coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.82))
        card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.5, thenDragTo: deckTarget)

        // The card should leave the board.
        XCTAssertFalse(card.waitForExistence(timeout: 10))
    }
}


extension XCUIApplication {
    func tapCoordinate(_ point: CGPoint) {
        let normalized = coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        normalized.withOffset(CGVector(dx: point.x, dy: point.y)).tap()
    }
}
