import XCTest

/// Opens each screen in demo mode and keeps a picture of it. CI collects the pictures so the design can be looked at
/// without a phone. Nothing here changes data: demo mode talks to no one.
final class ScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true
    }

    private func capture(_ scenario: String, settle: TimeInterval = 2.5, file: StaticString = #filePath, line: UInt = #line) {
        let app = XCUIApplication()
        app.launchArguments = ["-NOCTIS_DEMO", scenario, "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15), "The app didn't start for \(scenario)", file: file, line: line)
        Thread.sleep(forTimeInterval: settle)          // let the first animations finish
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = scenario
        attachment.lifetime = .keepAlways
        add(attachment)
        app.terminate()
    }

    func testWelcome() { capture("welcome", settle: 3.5) }
    func testEmail() { capture("email") }
    func testSetupLink() { capture("setup0") }
    func testSetupPersonality() { capture("setup1") }
    func testSetupVoice() { capture("setup2") }
    func testSetupConnect() { capture("setup3") }
    func testTonight() { capture("tonight") }
    func testTonightFresh() { capture("tonightFresh") }
    func testAssistant() { capture("assistant") }
    func testConnections() { capture("connections") }
    func testPeople() { capture("people") }
    func testPlace() { capture("place") }
    func testDevice() { capture("device") }
    func testDeviceUnlinked() { capture("unlinked") }
    func testDeviceOffline() { capture("offline") }
    func testChecking() { capture("checking") }
    func testProfile() { capture("profile") }
    func testDesign() { capture("design") }
}
