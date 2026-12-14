import Foundation
import XCTest
@testable import NoctisCore

final class FirmwareTests: XCTestCase {
    func testReadsEverythingNoctisSays() {
        let j = JSON.parse(#"{"v":"1.0.0","state":"available","auto":false,"checked":1800000000,"latest":"1.1.0","notes":"Smoother sunrise.","why":"an alarm rings within 90 minutes","cable":false,"pct":40,"last":"Updated to 1.0.0"}"#)!
        let fw = Firmware(json: j)
        XCTAssertEqual(fw?.version, "1.0.0")
        XCTAssertEqual(fw?.phase, .available)
        XCTAssertEqual(fw?.automatic, false)
        XCTAssertEqual(fw?.latest, "1.1.0")
        XCTAssertEqual(fw?.blockedBecause, "an alarm rings within 90 minutes")
        XCTAssertEqual(fw?.percent, 40)
        XCTAssertEqual(fw?.checked, Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertEqual(fw?.updateReady, true)
    }

    func testAnOldNoctisHasNoFirmwareBlock() {
        XCTAssertNil(RemoteState(json: ["board": "NOCTIS"]).firmware, "the app then offers no update")
        XCTAssertNil(Firmware(json: ["v": ""]))
        XCTAssertNil(Firmware(json: ["state": "idle"]))
    }

    func testAStateItDoesNotKnowCountsAsIdle() {
        XCTAssertEqual(Firmware(json: ["v": "1.0.0", "state": "something-new"])?.phase, .idle)
        XCTAssertEqual(Firmware(json: ["v": "1.0.0"])?.automatic, true, "automatic is the default")
    }

    func testTheStateCarriesIt() {
        let state = RemoteState(json: ["board": "NOCTIS", "fw": ["v": "2.0.0", "state": "idle"]])
        XCTAssertEqual(state.firmware?.version, "2.0.0")
        XCTAssertEqual(state.firmware?.updateReady, false)
    }

    // MARK: Over the sealed channel

    func testCheckInstallAndAutomaticReachNoctis() async throws {
        let (bridge, _, noctis, _) = try await linkedPair()
        noctis.fw = ["v": "1.0.0", "state": "idle", "auto": true]
        noctis.announces = "1.1.0"
        let found = try await bridge.firmwareCheck()
        XCTAssertEqual(found.firmware?.latest, "1.1.0")
        XCTAssertEqual(found.firmware?.updateReady, true)

        let off = try await bridge.firmwareAutomatic(false)
        XCTAssertEqual(off.firmware?.automatic, false)
        XCTAssertEqual(noctis.lastArgs["on"], .bool(false))

        let done = try await bridge.firmwareInstall(version: "1.1.0")
        XCTAssertEqual(noctis.installs, ["1.1.0"])
        XCTAssertEqual(done.firmware?.version, "1.1.0")
        XCTAssertEqual(noctis.ops, ["fwcheck", "fwauto", "fwinstall"])
    }

    func testNoctisSaysWhyNotNowInItsOwnWords() async throws {
        let (bridge, _, noctis, _) = try await linkedPair()
        noctis.fw = ["v": "1.0.0", "state": "available", "latest": "1.1.0"]
        noctis.installRefusal = "Not now: an alarm rings within 90 minutes."
        do {
            _ = try await bridge.firmwareInstall(version: "1.1.0")
            XCTFail("should have been refused")
        } catch let e as BridgeError {
            XCTAssertEqual(e.message, "Not now: an alarm rings within 90 minutes.")
        }
        XCTAssertEqual(noctis.installs, [])
    }
}

@MainActor
final class FirmwareModelTests: XCTestCase {
    private func linked(_ configure: (FakeNoctis) -> Void = { _ in }) async throws -> Harness {
        let h = try await Harness(linked: true)
        h.noctis.settings.nickname = "Angelo"
        h.noctis.fw = ["v": "1.0.0", "state": "idle", "auto": true]
        configure(h.noctis)
        h.model.updateWaits = [.milliseconds(5), .milliseconds(5)]
        h.model.installWaits = [.milliseconds(5), .milliseconds(5), .milliseconds(5)]
        await h.start()
        return h
    }

    func testTheModelShowsTheVersionAndNothingElseWhenUpToDate() async throws {
        let h = try await linked()
        XCTAssertEqual(h.model.firmware?.version, "1.0.0")
        XCTAssertEqual(h.model.firmware?.updateReady, false)
    }

    func testAnOldNoctisIsLeftAlone() async throws {
        let h = try await linked { $0.fw = nil }
        XCTAssertNil(h.model.firmware)
        await h.model.checkForUpdate()
        XCTAssertFalse(h.noctis.ops.contains("fwcheck"), "an old NOCTIS doesn't know the request")
    }

    func testCheckingFindsTheUpdate() async throws {
        let h = try await linked { $0.announces = "1.1.0" }
        await h.model.checkForUpdate()
        XCTAssertEqual(h.model.firmware?.latest, "1.1.0")
        XCTAssertEqual(h.model.firmware?.updateReady, true)
        XCTAssertFalse(h.model.isUpdating)
    }

    func testCheckingWithNothingNewSaysSo() async throws {
        let h = try await linked()
        await h.model.checkForUpdate()
        XCTAssertEqual(h.model.updateNote, "NOCTIS is up to date.")
    }

    func testInstallFollowsNoctisToTheNewVersion() async throws {
        let h = try await linked { $0.announces = "1.1.0" }
        await h.model.checkForUpdate()
        let ok = await h.model.installUpdate()
        XCTAssertTrue(ok)
        XCTAssertEqual(h.noctis.installs, ["1.1.0"])
        XCTAssertEqual(h.model.firmware?.version, "1.1.0")
        XCTAssertEqual(h.model.updateNote, "NOCTIS is now on version 1.1.0.")
    }

    func testARefusedInstallShowsNoctisWordsAndChangesNothing() async throws {
        let h = try await linked { $0.announces = "1.1.0"; $0.installRefusal = "Not now: NOCTIS is tracking tonight’s sleep." }
        await h.model.checkForUpdate()
        let ok = await h.model.installUpdate()
        XCTAssertFalse(ok)
        XCTAssertEqual(h.model.updateNote, "Not now: NOCTIS is tracking tonight’s sleep.")
        XCTAssertEqual(h.model.firmware?.version, "1.0.0")
    }

    func testAutomaticCanBeSwitchedOff() async throws {
        let h = try await linked()
        await h.model.setAutomaticUpdates(false)
        XCTAssertEqual(h.model.firmware?.automatic, false)
    }

    func testThereIsNothingToInstallBeforeAnUpdateIsFound() async throws {
        let h = try await linked()
        let ok = await h.model.installUpdate()
        XCTAssertFalse(ok)
        XCTAssertFalse(h.noctis.ops.contains("fwinstall"))
    }
}
