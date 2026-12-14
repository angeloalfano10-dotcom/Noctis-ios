import Foundation

/// NOCTIS's own software, as NOCTIS reports it in its state (`fw`). Nil on a NOCTIS that can't update over the internet:
/// old software, or no update key yet. The wire format is in the noctis-os repo, docs/OTA.md.
public struct Firmware: Equatable, Sendable {
    public enum Phase: String, Sendable {
        case idle, available, checking, installing
        /// A freshly installed version that has to prove itself for a few minutes before NOCTIS keeps it.
        case trial
    }

    public var version: String
    public var phase: Phase
    /// NOCTIS looks for updates and installs them by itself, on quiet days at quiet hours.
    public var automatic: Bool
    public var checked: Date?
    /// The version that can be installed, when there is one.
    public var latest: String?
    /// One line from us about what changed.
    public var notes: String
    /// Why it can't be installed this minute ("an alarm rings within 90 minutes"). Nil when it can.
    public var blockedBecause: String?
    /// This NOCTIS is too old to jump to the new version over the internet; a cable update comes first.
    public var needsCable: Bool
    public var percent: Int?
    /// The last thing worth telling the owner ("Updated to 1.0.1", "Update 1.0.2 didn’t work, NOCTIS went back to 1.0.1").
    public var last: String?

    public init(version: String, phase: Phase = .idle, automatic: Bool = true, checked: Date? = nil, latest: String? = nil,
                notes: String = "", blockedBecause: String? = nil, needsCable: Bool = false, percent: Int? = nil, last: String? = nil) {
        self.version = version
        self.phase = phase
        self.automatic = automatic
        self.checked = checked
        self.latest = latest
        self.notes = notes
        self.blockedBecause = blockedBecause
        self.needsCable = needsCable
        self.percent = percent
        self.last = last
    }

    public init?(json j: JSON) {
        guard j.objectValue != nil, let version = j["v"].string, !version.isEmpty, version.count <= 16 else { return nil }
        self.init(
            version: version,
            phase: Phase(rawValue: j["state"].stringValue) ?? .idle,
            automatic: j["auto"].bool ?? true,
            checked: j["checked"].double.map { Date(timeIntervalSince1970: $0) },
            latest: j["latest"].string.flatMap { $0.isEmpty ? nil : $0 },
            notes: String(j["notes"].stringValue.prefix(120)),
            blockedBecause: j["why"].string.flatMap { $0.isEmpty ? nil : $0 },
            needsCable: j["cable"].boolValue,
            percent: j["pct"].int,
            last: j["last"].string.flatMap { $0.isEmpty ? nil : String($0.prefix(120)) })
    }

    /// There is a newer version to install.
    public var updateReady: Bool { latest != nil && phase == .available }
    /// NOCTIS is in the middle of checking or installing.
    public var working: Bool { phase == .checking || phase == .installing }
}

/// What the app asks of NOCTIS about its software. Kept apart from `BridgeAPI`: only the real, sealed channel can do it.
public protocol FirmwareControl: Sendable {
    /// Asks NOCTIS to look for an update at its next quiet moment. The answer is the state as it is now: the finding shows up
    /// in a later state.
    func firmwareCheck() async throws -> RemoteState
    /// Asks NOCTIS to install this version, if it is still the announced one and now is a good moment.
    func firmwareInstall(version: String) async throws -> RemoteState
    func firmwareAutomatic(_ on: Bool) async throws -> RemoteState
}

extension SealedBridge: FirmwareControl {
    public func firmwareCheck() async throws -> RemoteState { state(try await call("fwcheck", timeout: 30)) }

    public func firmwareInstall(version: String) async throws -> RemoteState {
        state(try await call("fwinstall", args: ["v": .string(version)], timeout: 30))
    }

    public func firmwareAutomatic(_ on: Bool) async throws -> RemoteState {
        state(try await call("fwauto", args: ["on": .bool(on)], timeout: 30))
    }
}
