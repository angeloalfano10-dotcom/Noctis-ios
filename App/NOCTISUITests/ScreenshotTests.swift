import XCTest

/// Opens each screen in demo mode and keeps a picture of it. CI collects the pictures so the design can be looked at
/// without a phone. Nothing here changes data: demo mode talks to no one.
final class ScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true
    }

    private func keep(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Opens a scenario and keeps a picture of it. With `pages` above one, scrolls down and keeps one more picture each time.
    private func capture(_ scenario: String, pages: Int = 1, settle: TimeInterval = 2.5, file: StaticString = #filePath, line: UInt = #line) {
        let app = XCUIApplication()
        app.launchArguments = ["-NOCTIS_DEMO", scenario, "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15), "The app didn't start for \(scenario)", file: file, line: line)
        Thread.sleep(forTimeInterval: settle)          // let the first animations finish
        keep(scenario)
        if pages > 1 {
            for page in 2...pages {
                let scroll = app.scrollViews.firstMatch
                if scroll.exists { scroll.swipeUp(velocity: .slow) }
                Thread.sleep(forTimeInterval: 1.0)
                keep("\(scenario)-\(page)")
            }
        }
        app.terminate()
    }

    func testWelcome() { capture("welcome", settle: 3.5) }
    func testEmail() { capture("email") }
    func testSetupLink() { capture("setup0") }
    func testSetupPersonality() { capture("setup1") }
    func testSetupVoice() { capture("setup2") }
    func testSetupConnect() { capture("setup3") }
    func testTonight() { capture("tonight", pages: 3) }
    func testTonightFresh() { capture("tonightFresh") }
    func testAssistant() { capture("assistant", pages: 2) }
    func testConnections() { capture("connections", pages: 2) }
    func testPeople() { capture("people") }
    func testPlace() { capture("place") }
    func testDevice() { capture("device", pages: 3) }
    func testDeviceUnlinked() { capture("unlinked") }
    func testDeviceOffline() { capture("offline") }
    func testChecking() { capture("checking") }
    func testConsent() { capture("consent", pages: 2) }
    func testPreview() { capture("preview", pages: 2) }
    func testProfile() { capture("profile", pages: 2) }
    func testDesign() { capture("design", pages: 6) }
}
