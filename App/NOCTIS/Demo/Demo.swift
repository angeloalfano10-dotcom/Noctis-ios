#if DEBUG
import Foundation
import NoctisCore
import SwiftUI

/// Demo mode, for development and for the screenshots CI takes. It is compiled into debug builds only and is started with
/// the launch argument `-NOCTIS_DEMO <scenario>`. It never talks to NOCTIS, Firebase or the weather service, and every
/// screen it fills shows a "Demo" banner so it can't be mistaken for the real thing.
enum DemoScenario: String, CaseIterable {
    case welcome, email
    case setup0, setup1, setup2, setup3
    case tonight, tonightFresh, unlinked, offline, checking
    case assistant, connections, device, profile, people, place
    case design
}

@MainActor
enum Demo {
    static let scenario: DemoScenario? = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-NOCTIS_DEMO"), i + 1 < args.count else { return nil }
        return DemoScenario(rawValue: args[i + 1])
    }()

    /// The clock the demo keeps: always 21:14 today, so the screens read the same every time.
    static let clock: Date = {
        Calendar.current.date(bySettingHour: 21, minute: 14, second: 0, of: Date()) ?? Date()
    }()

    static let person = Person(uid: "demo", name: "Sam Rivera", email: "sam@example.com", verified: true, provider: .google)

    /// What a screen should open with, for a scenario.
    static var launchState: LaunchState {
        var s = LaunchState()
        guard let scenario else { return s }
        switch scenario {
        case .email: s.showsEmail = true
        case .setup1: s.setupStep = 1
        case .setup2: s.setupStep = 2
        case .setup3: s.setupStep = 3
        case .assistant: s.tab = .assistant
        case .connections: s.tab = .connections
        case .device, .unlinked, .offline: s.tab = .device
        case .profile: s.showsProfile = true
        case .people: s.tab = .connections; s.showsPeople = true
        case .place: s.tab = .connections; s.showsPlace = true
        case .design: s.showsDesign = true
        default: break
        }
        return s
    }

    static func makeModel(_ scenario: DemoScenario) -> AppModel {
        var local = LocalData()
        local.ai = AiSettings(nickname: "Sam", personality: .calm, voice: .emily, length: .short,
                              about: "I work early shifts and like a quiet evening. Remind me to stretch.")
        local.contacts = [Contact(name: "Maya", email: "maya@example.com"), Contact(name: "Dad", email: "dad@example.com")]
        local.place = Place(name: "Limassol", detail: "Limassol, Cyprus", lat: 34.68, lon: 33.04)

        let signedIn: Bool
        let linked: Bool
        var mode = DemoBridges.Mode.online(connected: true)
        switch scenario {
        case .welcome, .email, .design:
            signedIn = false; linked = false
        case .setup0:
            signedIn = true; linked = false; local.ai = AiSettings()
        case .setup1, .setup2, .setup3:
            signedIn = true; linked = true; local.ai = AiSettings(); local.contacts = []
            mode = .online(connected: false)
        case .tonightFresh:
            signedIn = true; linked = true; local.onboarded = true; local.ai.about = ""; local.contacts = []
            mode = .online(connected: false)
        case .unlinked:
            signedIn = true; linked = false; local.onboarded = true
        case .offline:
            signedIn = true; linked = true; local.onboarded = true; mode = .offline
        case .checking:
            signedIn = true; linked = true; local.onboarded = true; mode = .slow
        default:
            signedIn = true; linked = true; local.onboarded = true
        }

        let model = AppModel(
            account: DemoAccount(person: signedIn ? person : nil),
            store: DemoStore(local),
            secrets: DemoSecrets(link: linked ? DemoBridges.link : nil),
            weather: DemoWeather(),
            bridges: DemoBridges(mode: mode, now: clock),
            appleSignInEnabled: false,
            now: { clock },
            timeZoneIdentifier: { "Europe/Nicosia" },
            toastSeconds: 2.6,
            refreshInterval: 15)
        return model
    }
}

// MARK: - Stand-ins

@MainActor
final class DemoAccount: AccountService {
    var isConfigured: Bool { true }
    private(set) var current: Person?
    init(person: Person?) { current = person }

    func signInWithGoogle() async throws -> Person { try await signedIn() }
    func signInWithApple() async throws -> Person { try await signedIn() }
    func signIn(email: String, password: String) async throws -> Person { try await signedIn() }
    func createAccount(name: String, email: String, password: String) async throws -> Person { try await signedIn() }
    func sendPasswordReset(email: String) async throws {}
    func sendVerification() async throws {}
    func reload() async -> Person? { current }
    func rename(_ name: String) async throws { current?.name = name }
    func signOut() async { current = nil }
    func reauthenticate(_ method: ReauthMethod) async throws {}
    func deleteAccount() async throws { current = nil }

    private func signedIn() async throws -> Person {
        try? await Task.sleep(for: .milliseconds(600))
        current = Demo.person
        return Demo.person
    }
}

final class DemoStore: LocalStoring, @unchecked Sendable {
    private var data: LocalData
    private let lock = NSLock()
    init(_ data: LocalData) { self.data = data }
    func load() -> LocalData { lock.withLock { data } }
    func save(_ data: LocalData) throws { lock.withLock { self.data = data } }
    func clear() { lock.withLock { data = LocalData() } }
}

final class DemoSecrets: SecretStoring, @unchecked Sendable {
    private var link: Link?
    private let lock = NSLock()
    init(link: Link?) { self.link = link }
    func loadLink() -> Link? { lock.withLock { link } }
    func saveLink(_ link: Link) throws { lock.withLock { self.link = link } }
    func clearLink() { lock.withLock { link = nil } }
}

struct DemoWeather: WeatherServing {
    private static let places = [
        Place(name: "Limassol", detail: "Limassol, Cyprus", lat: 34.68, lon: 33.04),
        Place(name: "Lisbon", detail: "Lisbon, Portugal", lat: 38.72, lon: -9.14),
        Place(name: "Limburg", detail: "Hesse, Germany", lat: 50.38, lon: 8.06),
    ]

    func search(_ query: String) async throws -> [Place] {
        try? await Task.sleep(for: .milliseconds(250))
        let q = query.lowercased()
        return Self.places.filter { $0.name.lowercased().hasPrefix(q) || $0.detail.lowercased().contains(q) }
    }

    func guess(timeZoneIdentifier: String) async -> Place? { Self.places[0] }

    func tomorrow(at place: Place) async throws -> Morning {
        Morning(place: place.name, tempAt7: 14, words: "Mostly clear", high: 19, low: 11, rainChance: 10)
    }
}

struct DemoBridges: BridgeProviding {
    enum Mode: Equatable, Sendable {
        case online(connected: Bool)
        case offline
        case slow
    }

    static let link = Link(channel: "demo", key: Data(repeating: 7, count: 32), board: "NOCTIS", linkedAt: Date(timeIntervalSince1970: 1_765_000_000))
    let mode: Mode
    let now: Date

    func pair(code: String) async throws -> Link {
        try? await Task.sleep(for: .milliseconds(1100))
        guard code == "123456" else { throw BridgeError.noAnswerToCode }
        return Self.link
    }

    func bridge(for link: Link) -> any BridgeAPI { DemoBridge(mode: mode, now: now) }
}

final class DemoBridge: BridgeAPI, @unchecked Sendable {
    private let mode: DemoBridges.Mode
    private let now: Date
    private var state: RemoteState
    private let lock = NSLock()

    init(mode: DemoBridges.Mode, now: Date) {
        self.mode = mode
        self.now = now
        let connected: Bool
        if case .online(let c) = mode { connected = c } else { connected = true }
        state = RemoteState(
            board: "NOCTIS", assistant: true,
            calendar: Conn(available: true, linked: connected, account: connected ? "sam@example.com" : ""),
            gmail: Conn(available: true, linked: connected, account: connected ? "sam@example.com" : ""),
            settings: AiSettings(nickname: "Sam", personality: .calm, voice: .emily, length: .short,
                                 about: "I work early shifts and like a quiet evening. Remind me to stretch."),
            contacts: connected ? [Contact(name: "Maya", email: "maya@example.com"), Contact(name: "Dad", email: "dad@example.com")] : [],
            notes: connected ? [Note(to: "Maya", subject: "Running ten minutes late", at: "11 Dec 18:40"),
                                Note(to: "Dad", subject: "Dinner on Sunday", at: "09 Dec 20:05")] : [],
            now: "2026-12-12 21:14", voiceConsole: false)
    }

    private func gate() async throws {
        switch mode {
        case .online: try? await Task.sleep(for: .milliseconds(200))
        case .offline: throw BridgeError.offline
        case .slow: try await Task.sleep(for: .seconds(3600))
        }
    }

    private func current() -> RemoteState { lock.withLock { state } }
    private func update(_ change: (inout RemoteState) -> Void) -> RemoteState {
        lock.withLock { change(&state); return state }
    }

    func hello(who: Person?) async throws -> RemoteState { try await gate(); return current() }
    func settings(_ settings: AiSettings) async throws -> RemoteState { try await gate(); return update { $0.settings = settings } }
    func contacts(_ list: [Contact]) async throws -> RemoteState { try await gate(); return update { $0.contacts = list } }

    func connect(_ toolkit: Toolkit) async throws -> ConnectResult {
        try await gate()
        return .link(URL(string: "https://offhours.tech/")!)
    }

    func disconnect(_ toolkit: Toolkit) async throws -> RemoteState {
        try await gate()
        return update { s in
            if toolkit == .calendar { s.calendar.linked = false; s.calendar.account = "" } else { s.gmail.linked = false; s.gmail.account = "" }
        }
    }

    func events(days: Int) async throws -> [CalendarEvent] {
        try await gate()
        let tomorrow = Words.tomorrowKey(from: now)
        let later = Words.tomorrowKey(from: Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now)
        return [CalendarEvent(title: "Standup with the team", start: tomorrow + " 08:30", allDay: false),
                CalendarEvent(title: "Lunch with Maya", start: tomorrow + " 13:00", allDay: false),
                CalendarEvent(title: "Dentist", start: later + " 10:00", allDay: false)]
    }

    func unlink() async throws { try await gate() }
}

/// Said on every demo screen, so sample data can't be mistaken for the real thing.
struct DemoBanner: View {
    var body: some View {
        Text("Demo, sample data")
            .noctis(.small, .amber)
            .padding(.horizontal, 12)
            .frame(minHeight: 24)
            .background(Capsule().fill(Ink.amber.opacity(0.14)))
            .overlay(Capsule().strokeBorder(Ink.amber.opacity(0.4), lineWidth: 1))
            .allowsHitTesting(false)
            .accessibilityLabel("Demo mode. Sample data.")
    }
}
#endif
