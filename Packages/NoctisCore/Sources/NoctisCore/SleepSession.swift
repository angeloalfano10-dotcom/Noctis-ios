import Foundation
import Observation

/// Whether the app may use the microphone.
public enum MicrophoneAccess: Sendable, Equatable {
    case notAsked, allowed, refused
}

/// Hears the room through the night. The phone's microphone today; NOCTIS's own microphone can stand in later behind the
/// same calls. Nothing heard is kept: only how loud each moment was and which sounds were recognised.
@MainActor
public protocol SleepListening: AnyObject {
    var access: MicrophoneAccess { get }
    func requestAccess() async -> Bool
    /// Starts hearing. `level` is called about ten times a second with the loudness of that moment in dBFS, `sound` when a
    /// sound is recognised. Both are called on the main actor.
    func start(level: @escaping @MainActor (Double) -> Void, sound: @escaping @MainActor (SleepSound) -> Void) throws
    func stop()
}

/// NOCTIS, which keeps the alarms and rings them. The phone never rings: it only tells NOCTIS when a light moment comes.
@MainActor
public protocol NoctisWaking: AnyObject {
    /// The alarms set on NOCTIS, nil when it can't take them from the phone.
    var alarms: [DeviceAlarm]? { get }
    /// Tells NOCTIS that now is a light moment inside the alarm's window. True when NOCTIS took it.
    func wakeNow(alarm: DeviceAlarm) async -> Bool
}

extension AppModel: NoctisWaking {}

/// One night, from "Start sleep" to "I'm up": listens, turns what it hears into slices, and when NOCTIS has an alarm with a
/// window, tells NOCTIS the moment you are sleeping lightly inside it. NOCTIS rings at the alarm's time either way.
@MainActor
@Observable
public final class SleepSession {
    public enum State: Equatable, Sendable {
        /// Nothing running.
        case idle
        /// Listening through the night.
        case tracking
        /// The night is over and its summary is showing.
        case morning
    }

    public enum Problem: Equatable, Sendable {
        /// The microphone is turned off for the app in Settings.
        case microphoneOff
        /// The microphone couldn't be started (another app is using it, or a call).
        case couldNotListen
    }

    public private(set) var state: State = .idle
    public private(set) var problem: Problem?
    /// When the night began.
    public private(set) var started: Date?
    /// The slices heard so far tonight.
    public private(set) var slices: [SleepEpoch] = []
    /// How loud the room is right now, in decibels above its own quiet, smoothed for the meter.
    public private(set) var loudness: Double = 0
    /// When NOCTIS was told it was a light moment to wake you, tonight.
    public private(set) var lightWake: Date?
    /// The night that just ended, for the morning screen.
    public private(set) var finished: SleepNight?
    /// Whether the night that just ended was too short to keep.
    public private(set) var finishedTooShort = false

    public let book: SleepBook

    /// A night shorter than this isn't kept: it was a try, or a mistake.
    public static let shortest: TimeInterval = 10 * 60
    /// A night still running after this long was forgotten: it ends by itself.
    public static let longest: TimeInterval = 16 * 3600

    @ObservationIgnored private let listener: any SleepListening
    @ObservationIgnored private weak var noctis: (any NoctisWaking)?
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private var builder = EpochBuilder()
    @ObservationIgnored private var nightID = UUID()
    @ObservationIgnored private var slicesSaved = 0
    /// The alarm moment NOCTIS has been told about (or is being told about), so it is told once.
    @ObservationIgnored private var signalled: String?
    @ObservationIgnored private var lastTry: Date?

    public init(book: SleepBook, listener: any SleepListening, noctis: (any NoctisWaking)?,
                now: @escaping () -> Date = Date.init, calendar: Calendar = .current) {
        self.book = book
        self.listener = listener
        self.noctis = noctis
        self.now = now
        self.calendar = calendar
        recover()
    }

    /// A night that was being tracked when the app was closed is kept as it was.
    private func recover() {
        guard let night = book.takeInProgress(), let last = night.epochs.last else { return }
        let end = last.start.addingTimeInterval(SleepEpoch.seconds)
        guard end.timeIntervalSince(night.start) >= Self.shortest else { return }
        book.add(SleepNight(id: night.id, start: night.start, end: end, epochs: night.epochs, lightWake: night.lightWake,
                            sample: night.sample))
    }

    public var isTracking: Bool { state == .tracking }

    /// How long tonight has been tracked.
    public func elapsed(at moment: Date? = nil) -> TimeInterval {
        guard let started else { return 0 }
        return max(0, (moment ?? now()).timeIntervalSince(started))
    }

    /// The alarm on NOCTIS that rings next, and when: what tonight's light moment is for.
    public var nextAlarm: (alarm: DeviceAlarm, at: Date)? {
        guard let alarms = noctis?.alarms else { return nil }
        return DeviceAlarm.nextRing(alarms, after: now(), calendar: calendar)
    }

    // MARK: Going to bed

    /// Starts the night. Asks for the microphone first if it hasn't been asked.
    public func start() async {
        guard state == .idle else { return }
        problem = nil
        switch listener.access {
        case .refused:
            problem = .microphoneOff
            return
        case .notAsked:
            guard await listener.requestAccess() else {
                problem = .microphoneOff
                return
            }
        case .allowed:
            break
        }
        builder = EpochBuilder()
        slices = []
        slicesSaved = 0
        signalled = nil
        lastTry = nil
        lightWake = nil
        loudness = 0
        nightID = UUID()
        do {
            try listener.start(level: { [weak self] db in self?.hear(db) },
                               sound: { [weak self] sound in self?.heard(sound) })
        } catch {
            problem = .couldNotListen
            return
        }
        started = now()
        state = .tracking
    }

    private func hear(_ db: Double) {
        guard state == .tracking else { return }
        let moment = now()
        let done = builder.add(level: db, at: moment)
        let above = max(0, (db.isFinite ? db : -120) - builder.floor)
        loudness = loudness * 0.85 + above * 0.15
        if !done.isEmpty {
            slices.append(contentsOf: done)
            if slices.count - slicesSaved >= 10 { saveProgress() }
            check(at: moment)
        }
    }

    private func heard(_ sound: SleepSound) {
        guard state == .tracking else { return }
        builder.heard(sound)
    }

    /// Looks at the clock. The app calls this now and then, so a forgotten night ends by itself.
    public func tick() {
        guard state == .tracking else { return }
        if elapsed() >= Self.longest {
            wakeUp()
            return
        }
        check(at: now())
    }

    private func check(at moment: Date) {
        guard state == .tracking, let noctis, let next = nextAlarm else { return }
        let key = next.alarm.id + "@" + String(Int(next.at.timeIntervalSince1970))
        guard signalled != key, lastTry.map({ moment.timeIntervalSince($0) >= 60 }) ?? true,
              SmartWake.shouldWake(now: moment, alarm: next.at, window: next.alarm.window, recent: slices) else { return }
        signalled = key
        lastTry = moment
        Task { [weak self] in
            let took = await noctis.wakeNow(alarm: next.alarm)
            guard let self else { return }
            if took {
                self.lightWake = moment
                self.saveProgress()
            } else if self.signalled == key {
                self.signalled = nil      // try again at the next light moment
            }
        }
    }

    // MARK: The morning

    /// "I'm up": ends the night and keeps it.
    public func wakeUp() {
        guard state == .tracking else { return }
        listener.stop()
        if let last = builder.finish() { slices.append(last) }
        let begin = started ?? now()
        let end = now()
        let night = SleepNight(id: nightID, start: begin, end: end, epochs: slices, lightWake: lightWake)
        finishedTooShort = end.timeIntervalSince(begin) < Self.shortest
        if !finishedTooShort { book.add(night) }
        book.keepInProgress(nil)
        finished = night
        state = .morning
        started = nil
        loudness = 0
    }

    /// Leaves the morning summary.
    public func closeMorning() {
        guard state == .morning else { return }
        finished = nil
        finishedTooShort = false
        slices = []
        state = .idle
    }

    /// Opens the morning summary for a night that is already kept: the preview and the screenshots use it.
    public func showMorning(for night: SleepNight) {
        guard state == .idle else { return }
        finished = night
        finishedTooShort = false
        state = .morning
    }

    /// Forgets every night and stops listening (account deletion, or the owner asked).
    public func eraseAll() {
        listener.stop()
        state = .idle
        started = nil
        slices = []
        finished = nil
        book.keepInProgress(nil)
        book.eraseAll()
    }

    private func saveProgress() {
        guard let started else { return }
        slicesSaved = slices.count
        let end = slices.last.map { $0.start.addingTimeInterval(SleepEpoch.seconds) } ?? now()
        book.keepInProgress(SleepNight(id: nightID, start: started, end: end, epochs: slices, lightWake: lightWake))
    }
}
