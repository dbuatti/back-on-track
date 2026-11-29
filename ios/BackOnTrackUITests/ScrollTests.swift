import XCTest

/// Guards the one thing a calm app must never break: a page you can scroll.
/// The wind-down page is the longest one in the app, so it is the canary.
final class ScrollTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        // Argument-domain defaults, so the test never depends on whatever the
        // simulator already had installed.
        app.launchArguments = [
            "-bot.localOnly", "YES",
            "-bot.onboardingComplete", "YES",
            "-bot.skipQuestionnaire", "YES"
        ]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        return app
    }

    func testWindDownPageScrolls() {
        let app = launch()

        // Day mode: reach the page through its tab. Wind-down mode already
        // presents it full screen, so the tab bar is simply absent.
        let windDownTab = app.tabBars.buttons["Wind down"]
        if windDownTab.waitForExistence(timeout: 5) {
            windDownTab.tap()
        }

        let marker = app.staticTexts["A note on waking"]
        XCTAssertTrue(marker.waitForExistence(timeout: 10), "The wind down page should be showing")

        let before = marker.frame.minY
        app.swipeUp()
        app.swipeUp()
        let after = marker.frame.minY

        XCTAssertLessThan(after, before - 40, "The wind down page should scroll: content must move up")
    }
}
