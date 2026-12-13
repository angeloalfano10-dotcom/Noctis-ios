#if DEBUG
import Foundation
import NoctisCore

/// Demo mode, for development and for the screenshots CI takes. It is compiled into debug builds only and is started with
/// the launch argument `-NOCTIS_DEMO <scenario>`. It never talks to NOCTIS, Firebase or the weather service, and every
/// screen it fills shows a "Demo" banner so it can't be mistaken for the real thing.
enum DemoScenario: String, CaseIterable {
    case welcome, email
    case setup0, setup1, setup2, setup3
    case tonight, tonightFresh, unlinked, offline, checking
    case sleep, sleepEmpty, night, morning
    case assistant, connections, device, profile, people, place
    case consent, preview
    case design
}

enum Demo {
    static let scenario: DemoScenario? = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-NOCTIS_DEMO"), i + 1 < args.count else { return nil }
        return DemoScenario(rawValue: args[i + 1])
    }()

    /// Store pictures are taken without the banner; everything else about them is the same sample data.
    static let hidesBanner = ProcessInfo.processInfo.arguments.contains("-NOCTIS_NO_BANNER")

    /// `-NOCTIS_APPEARANCE dark` (or `light`) opens the demo in that appearance. A test can't change the simulator's Settings and
    /// the simulator ignores `-AppleInterfaceStyle`, so the screenshots ask the app itself.
    static let appearance: String? = {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-NOCTIS_APPEARANCE"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }()

    /// The clock the demo keeps: always 21:14 today, so the screens read the same every time.
    static let clock: Date = {
        Calendar.current.date(bySettingHour: 21, minute: 14, second: 0, of: Date()) ?? Date()
    }()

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
        case .sleep, .sleepEmpty: s.tab = .sleep
        case .consent: s.tab = .device; s.showsConsent = true
        case .profile: s.showsProfile = true
        case .people: s.tab = .connections; s.showsPeople = true
        case .place: s.tab = .connections; s.showsPlace = true
        case .design: s.showsDesign = true
        default: break
        }
        return s
    }

    @MainActor
    static func makeModel(_ scenario: DemoScenario) -> AppModel {
        var local = LocalData()
        local.ai = Sample.settings
        local.contacts = Sample.people
        local.place = Sample.place

        let signedIn: Bool
        let linked: Bool
        var mode = SampleBridges.Mode.online(connected: true)
        switch scenario {
        case .welcome, .email, .design, .preview:
            signedIn = false; linked = false
        case .setup0:
            signedIn = true; linked = false; local.ai = AiSettings()
        case .setup1, .setup2, .setup3:
            signedIn = true; linked = true; local.ai = AiSettings(); local.contacts = []
            mode = .online(connected: false)
        case .tonightFresh, .sleepEmpty:
            signedIn = true; linked = true; local.onboarded = true; local.ai.about = ""; local.contacts = []
            mode = .online(connected: false)
        case .unlinked, .consent:
            signedIn = true; linked = false; local.onboarded = true
        case .offline:
            signedIn = true; linked = true; local.onboarded = true; mode = .offline
        case .checking:
            signedIn = true; linked = true; local.onboarded = true; mode = .slow
        default:
            signedIn = true; linked = true; local.onboarded = true
        }
        // Linked screens have been through the agreement; the ones that show it haven't.
        if linked { local.sharingAllowedAt = clock }

        let fixedClock = clock
        let model = AppModel(
            account: SampleAccount(person: signedIn ? Sample.person : nil),
            store: SampleStore(local),
            secrets: SampleSecrets(link: linked ? Sample.link(now: fixedClock) : nil),
            weather: SampleWeather(),
            bridges: SampleBridges(mode: mode, now: fixedClock),
            deviceCalendar: SampleDeviceCalendar(now: fixedClock),
            appleSignInEnabled: false,
            now: { fixedClock },
            timeZoneIdentifier: { "Europe/Nicosia" },
            toastSeconds: 2.6,
            refreshInterval: 15)
        return model
    }

    /// The nights for a scenario: a sample week, or none for the first-night screens. The night screen is started already,
    /// as if bedtime was two hours ago.
    @MainActor
    static func makeSleep(_ scenario: DemoScenario, model: AppModel) -> SleepSession {
        let fresh: Set<DemoScenario> = [.welcome, .email, .setup0, .setup1, .setup2, .setup3, .tonightFresh, .sleepEmpty, .unlinked, .consent]
        let book = SleepBook(store: MemorySleepStore(),
                             samples: fresh.contains(scenario) ? [] : SampleSleep.week(endingOn: clock))
        let time = DemoTime(clock.addingTimeInterval(-2 * 3600 - 5 * 60))
        let session = SleepSession(book: book, listener: PretendListener(), noctis: model, now: { time.now })
        switch scenario {
        case .night:
            Task { @MainActor in
                await session.start()
                time.now = clock
            }
        case .morning:
            if let last = book.latest { session.showMorning(for: last) }
        default:
            time.now = clock
        }
        return session
    }
}

/// The demo's clock, which the night screen moves on once its night has started.
@MainActor
final class DemoTime {
    var now: Date
    init(_ now: Date) { self.now = now }
}
#endif
