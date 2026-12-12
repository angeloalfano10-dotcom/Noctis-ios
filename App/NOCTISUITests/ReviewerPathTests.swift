import XCTest

/// The way someone with no NOCTIS in their hands (an App Review tester, a friend) gets through the whole app: from the first
/// screen, without an account, into the preview with sample data, and back out. Runs on the debug demo's stand-ins, so it
/// talks to no one.
final class ReviewerPathTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func keep(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testFromTheFirstScreenIntoThePreviewAndBack() {
        let app = XCUIApplication()
        app.launchArguments = ["-NOCTIS_DEMO", "welcome", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()

        let guest = app.buttons["Use without an account"]
        XCTAssertTrue(guest.waitForExistence(timeout: 15), "The first screen has no way in without an account")
        guest.tap()

        let lookAround = app.buttons["Look around with sample data"]
        XCTAssertTrue(lookAround.waitForExistence(timeout: 10), "Linking has no way to look around without a NOCTIS")
        lookAround.tap()

        XCTAssertTrue(app.descendants(matching: .any)["Preview, sample data"].waitForExistence(timeout: 10), "The preview doesn't say it is a preview")
        XCTAssertTrue(app.tabBars.buttons["Tonight"].exists)
        keep("reviewer-1-tonight")

        for tab in ["Assistant", "Connections", "NOCTIS"] {
            app.tabBars.buttons[tab].tap()
            Thread.sleep(forTimeInterval: 1.0)
            keep("reviewer-2-\(tab)")
        }
        XCTAssertTrue(app.descendants(matching: .any)["NOCTIS: Online"].waitForExistence(timeout: 10), "The sample NOCTIS should be online")

        // The sample-data strip must not sit on top of the way to the profile: that is where the privacy notice, the
        // sharing switch and account deletion are.
        let profile = app.buttons["Profile"]
        XCTAssertTrue(profile.waitForExistence(timeout: 5) && profile.isHittable, "The avatar, the way to the profile, is covered")
        profile.tap()
        XCTAssertTrue(app.descendants(matching: .any)["Sample data. Nothing here is sent or saved."].waitForExistence(timeout: 10),
                      "The profile doesn't say it belongs to the preview")
        keep("reviewer-3-profile")
        app.buttons["Close"].tap()
        XCTAssertTrue(profile.waitForExistence(timeout: 10) && profile.isHittable, "Closing the profile should land back on the tabs")

        let leave = app.buttons["Leave preview"]
        XCTAssertTrue(leave.exists)
        leave.tap()
        XCTAssertTrue(app.buttons["Use without an account"].waitForExistence(timeout: 10) || app.buttons["Link"].waitForExistence(timeout: 10),
                      "Leaving the preview should land back where it started")
        XCTAssertFalse(app.descendants(matching: .any)["Preview, sample data"].exists)
    }

    /// The device is a third of the screen, and people will start a swipe on it. The page has to scroll like it does anywhere else.
    func testASwipeThatBeginsOnTheDeviceStillScrollsThePage() {
        for slow in [false, true] {
            let app = XCUIApplication()
            app.launchArguments = ["-NOCTIS_DEMO", "device", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
            app.launch()
            let status = app.staticTexts["Status"].firstMatch
            XCTAssertTrue(status.waitForExistence(timeout: 15), "The NOCTIS tab didn't open")
            Thread.sleep(forTimeInterval: 2.0)
            let before = status.frame.minY
            let device = app.scrollViews.firstMatch.buttons["NOCTIS"].firstMatch
            XCTAssertTrue(device.exists, "The device isn't there to touch")
            if slow { device.swipeUp(velocity: .slow) } else { device.swipeUp() }
            Thread.sleep(forTimeInterval: 1.0)
            let after = status.frame.minY
            XCTAssertLessThan(after, before - 40, "A \(slow ? "slow" : "quick") swipe that begins on the device doesn't scroll the page (\(before) to \(after))")
            app.terminate()
        }
    }

    func testTheAgreementComesBeforeAnythingIsSent() {
        let app = XCUIApplication()
        app.launchArguments = ["-NOCTIS_DEMO", "consent", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let agree = app.buttons["Agree and continue"]
        XCTAssertTrue(agree.waitForExistence(timeout: 15), "The agreement sheet didn't open")
        XCTAssertTrue(app.buttons["Not now"].exists, "There has to be a way to say no")
        XCTAssertTrue(app.descendants(matching: .any)["What is shared"].exists)
        XCTAssertTrue(app.descendants(matching: .any)["Who receives it"].exists)
        keep("consent-sheet")
        app.buttons["Not now"].tap()
        XCTAssertTrue(app.buttons["Link"].waitForExistence(timeout: 10), "After saying no, the code screen is still there and nothing was linked")
    }
}
