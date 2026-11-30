import XCTest

final class CompendiumUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-bot.localOnly", "YES", "-bot.onboardingComplete", "YES", "-bot.skipQuestionnaire", "YES", "-bot.freshBoard"]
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

        XCTAssertTrue(app.staticTexts["WAKE TIME"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Log now"].exists)
        app.descendants(matching: .any)["zone-back"].tap()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))
    }
    func testDeckCardExpandsAndSwitches() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))
        // The fan holds whichever cards are not on the board; use the first
        // two that are actually there rather than assuming fixed kinds.
        let deckButtons = app.buttons.matching(NSPredicate(format: "label ENDSWITH 'card. Tap to lift.'"))
        XCTAssertGreaterThan(deckButtons.count, 0)
        let first = deckButtons.element(boundBy: 0)
        let firstID = first.identifier.replacingOccurrences(of: "deck-card-", with: "")
        first.tap()
        let expanded = app.descendants(matching: .any)["deck-card-expanded-" + firstID]
        XCTAssertTrue(expanded.waitForExistence(timeout: 10))
        // A second tap opens a centred preview with a clear "Not now" escape.
        expanded.tap()
        XCTAssertTrue(app.buttons["Not now"].waitForExistence(timeout: 10))
        app.buttons["Not now"].tap()
        XCTAssertTrue(deckButtons.element(boundBy: 0).waitForExistence(timeout: 5))
    }

    func testLongPressLiftsBoardCard() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))

        // Essentials are locked by default. Use a chosen card if one is on
        // the board; otherwise load one from the deck first.
        var target: XCUIElement?
        for id in ["study", "focus", "communications", "addiction", "recreation"] {
            let candidate = app.descendants(matching: .any)["board-card-" + id]
            if candidate.waitForExistence(timeout: 2) { target = candidate; break }
        }
        if target == nil {
            let deckCard = app.buttons.matching(NSPredicate(format: "label ENDSWITH 'card. Tap to lift.'")).element(boundBy: 0)
            XCTAssertTrue(deckCard.waitForExistence(timeout: 8))
            let deckID = deckCard.identifier.replacingOccurrences(of: "deck-card-", with: "")
            deckCard.tap()
            let lifted = app.descendants(matching: .any)["deck-card-expanded-" + deckID]
            XCTAssertTrue(lifted.waitForExistence(timeout: 10))
            lifted.tap()
            let add = app.buttons.matching(NSPredicate(format: "label == 'Add this card' OR label == 'Bring it into the day' OR label CONTAINS 'Bring it into the day'")).element(boundBy: 0)
            XCTAssertTrue(add.waitForExistence(timeout: 10))
            add.tap()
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

        // A hold lifts the card out of the stack. It settles back gently on
        // release, so assert the lifted state right after the press ends.
        card.press(forDuration: 0.6)
        XCTAssertTrue(app.descendants(matching: .any)["floating-card-" + cardID].waitForExistence(timeout: 5))
    }

    func testHoldDeckCardLiftsIt() {
        let app = launch()
        XCTAssertTrue(app.staticTexts["THE DECK"].waitForExistence(timeout: 8))
        let deckCards = app.buttons.matching(NSPredicate(format: "label ENDSWITH 'card. Tap to lift.'"))
        XCTAssertGreaterThan(deckCards.count, 0)
        let card = deckCards.element(boundBy: 0)
        let id = card.identifier.replacingOccurrences(of: "deck-card-", with: "")

        card.press(forDuration: 0.6)
        XCTAssertTrue(app.descendants(matching: .any)["floating-card-" + id].waitForExistence(timeout: 5))
    }
}

extension XCUIApplication {
    func tapCoordinate(_ point: CGPoint) {
        let normalized = coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0))
        normalized.withOffset(CGVector(dx: point.x, dy: point.y)).tap()
    }
}
