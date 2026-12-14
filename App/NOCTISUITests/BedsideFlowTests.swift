import XCTest

final class BedsideFlowTests: XCTestCase {
    private func launch(_ scenario: String) -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-NOCTIS_DEMO", scenario, "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        return app
    }

    func testLastNightOpensStatsAndTrends() {
        let app = launch("tonight")
        let stat = app.buttons["last-night-stats"]
        XCTAssertTrue(stat.waitForExistence(timeout: 15))
        if !stat.isHittable { app.swipeUp() }
        stat.tap()
        XCTAssertTrue(app.tabBars.buttons["Sleep"].isSelected)
        XCTAssertTrue(app.staticTexts["Estimated time in each stage"].waitForExistence(timeout: 5))
        let range = app.buttons["30 days"]
        for _ in 0..<4 where !range.isHittable { app.swipeUp() }
        range.tap()
        XCTAssertTrue(range.isSelected)
        app.buttons["90 days"].tap()
        XCTAssertTrue(app.buttons["90 days"].isSelected)
    }

    func testAlarmEditsFromTonight() {
        let app = launch("tonight")
        let alarm = app.buttons["edit-next-alarm"]
        XCTAssertTrue(alarm.waitForExistence(timeout: 15))
        alarm.tap()
        XCTAssertTrue(app.buttons["Save on NOCTIS"].waitForExistence(timeout: 5))
        app.buttons["Close"].tap()
        XCTAssertTrue(alarm.waitForExistence(timeout: 5))
    }

    func testNightCanBeMinimizedWithoutEndingIt() {
        let app = launch("night")
        let minimize = app.buttons["Minimize sleep mode"]
        XCTAssertTrue(minimize.waitForExistence(timeout: 15))
        minimize.tap()
        let resume = app.buttons["Return to sleep mode"]
        XCTAssertTrue(resume.waitForExistence(timeout: 5))
        if !resume.isHittable { app.swipeUp() }
        resume.tap()
        XCTAssertTrue(minimize.waitForExistence(timeout: 5))
    }

    func testMorningExitIsAlwaysVisible() {
        let app = launch("morning")
        let done = app.buttons["Done"]
        XCTAssertTrue(done.waitForExistence(timeout: 15))
        XCTAssertTrue(done.isHittable)
        done.tap()
        XCTAssertTrue(app.tabBars.buttons["Tonight"].waitForExistence(timeout: 5))
    }
}
