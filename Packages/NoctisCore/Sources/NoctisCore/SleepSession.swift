import Foundation
import Observation

/// Whether the app may use the microphone.
public enum MicrophoneAccess: Sendable, Equatable {
    case notAsked, allowed, refused
}

/// Hears the room through the night. The phone's microphone today; NOCTIS's own microphone can stand in later behind the
/// same two calls. Nothing heard is kept: only how loud each moment was and which sounds were recognised.
@MainActor
public protocol SleepListening: AnyObject {
    var access: MicrophoneAccess { get }
    func requestAccess() async -> Bool
    /// Starts hearing. `level` is called about ten times a second with the loudness of that moment in dBFS, `sound` when a
    /// sound is recognised. Both are called on the main actor.
    func start(level: @escaping @MainActor (Double) -> Void, sound: @escaping @MainActor (SleepSound) -> Void) throws
    func stop()
}

/// What rings in the morning.
@MainActor
public protocol WakeAlarming: AnyObject {
    /// Asks to ring alarms, where the phone asks. Returns whether it may.
    func requestAccess() async -> Bool
    /// Sets the alarm that rings at the latest time even if the app is closed in the night.
    func arm(at date: Date) async
    /// Rings now.
    func ring() async
    /// Stops the ringing and anything still set.
    func silence()
}

/// One night, from "Start sleep" to the morning: listens, turns what it hears into slices, rings at a light moment inside the
/// wake window (or at the time itself), and keeps the night.
@MainActor
@Observable
public final class SleepSession {
    public enum State: Equatable, Sendable {
        /// Nothing running.
        case idle
        /// Listening through the night.
        case tracking
        /// The alarm is ringing.
        case ringing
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
    /// The latest moment the alarm rings, nil when tracking without an alarm.
    public private(set) var alarm: Date?
    /// Minutes before `alarm` in which a light moment wakes you.
    public private(set) var window = 0
    /// The slices heard so far tonight.
    public private(set) var slices: [SleepEpoch] = []
    /// How loud the room is right now, in decibels above its own quiet, smoothed for the meter.
    public private(set) var loudness: Double = 0
    public private(set) var snoozes = 0
    /// The night that just ended, for the morning screen.
    public private(set) var finished: SleepNight?
    /// Whether the night that just ended was too short to keep.
    public private(set) var finishedTooShort = false

    public let book: SleepBook

    /// How long a snooze lasts.
    public static let snoozeMinutes = 9
    /// A night shorter than this isn't kept: it was a try, or a mistake.
    public static let shortest: TimeInterval = 10 * 60

    @ObservationIgnored private let listener: any SleepListening
    @ObservationIgnored private let alarmer: any WakeAlarming
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private var builder = EpochBuilder()
    @ObservationIgnored private var nightID = UUID()
    @ObservationIgnored private var slicesSaved = 0
    @ObservationIgnored private var rangAt: Date?

    public init(book: SleepBook, listener: any SleepListening, alarm: any WakeAlarming, now: @escaping () -> Date = Date.init) {
        self.book = book
        self.listener = listener
        self.alarmer = alarm
        self.now = now
        recover()
    }

    /// A night that was being tracked when the app was closed is kept as it was.
    private func recover() {
        guard let night = book.takeInProgress(), let last = night.epochs.last else { return }
        let end = last.start.addingTimeInterval(SleepEpoch.seconds)
        guard end.timeIntervalSince(night.start) >= Self.shortest else { return }
        book.add(SleepNight(id: night.id, start: night.start, end: end, epochs: night.epochs, alarmRang: night.alarmRang,
                            sample: night.sample))
    }

    public var isRunning: Bool { state == .tracking || state == .ringing }

    /// How long tonight has been tracked.
    public func elapsed(at moment: Date? = nil) -> TimeInterval {
        guard let started else { return 0 }
        return max(0, (moment ?? now()).timeIntervalSince(started))
    }

    // MARK: Going to bed

    /// Starts the night with the wake-up plan. Asks for the microphone first if it hasn't been asked.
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
        let plan = book.plan
        let begin = now()
        if plan.on {
            let at = plan.next(after: begin)
            alarm = at
            window = plan.window
            _ = await alarmer.requestAccess()
            await alarmer.arm(at: at)
        } else {
            alarm = nil
            window = 0
        }
        builder = EpochBuilder()
        slices = []
        slicesSaved = 0
        rangAt = nil
        snoozes = 0
        loudness = 0
        nightID = UUID()
        started = begin
        do {
            try listen()
        } catch {
            alarmer.silence()
            alarm = nil
            started = nil
            problem = .couldNotListen
            return
        }
        state = .tracking
    }

    private func listen() throws {
        try listener.start(level: { [weak self] db in self?.hear(db) },
                           sound: { [weak self] sound in self?.heard(sound) })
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

    /// Looks at the clock. The app calls this every few seconds as well, so the alarm rings even if the microphone goes quiet.
    public func tick() {
        check(at: now())
    }

    private func check(at moment: Date) {
        guard state == .tracking, let alarm else { return }
        if SmartWake.shouldRing(now: moment, alarm: alarm, window: window, recent: slices) {
            ring(at: moment)
        }
    }

    private func ring(at moment: Date) {
        listener.stop()
        if let last = builder.finish() { slices.append(last) }
        rangAt = moment
        state = .ringing
        saveProgress()
        Task { await alarmer.ring() }
    }

    // MARK: The morning

    /// Nine more minutes. Listening goes on, and the alarm rings at the end of them whatever the phase.
    public func snooze() {
        guard state == .ringing else { return }
        alarmer.silence()
        let at = now().addingTimeInterval(Double(Self.snoozeMinutes) * 60)
        alarm = at
        window = 0
        snoozes += 1
        do {
            try listen()
        } catch {
            // The alarm still rings at the end of the snooze; only that bit of the night goes unheard.
        }
        state = .tracking
        Task { await alarmer.arm(at: at) }
    }

    /// "I'm up": stops the alarm, or ends the night early, and keeps it.
    public func wakeUp() {
        guard isRunning else { return }
        listener.stop()
        alarmer.silence()
        if let last = builder.finish() { slices.append(last) }
        let begin = started ?? now()
        let end = now()
        let night = SleepNight(id: nightID, start: begin, end: end, epochs: slices, alarmRang: rangAt)
        finishedTooShort = end.timeIntervalSince(begin) < Self.shortest
        if !finishedTooShort { book.add(night) }
        book.keepInProgress(nil)
        finished = night
        state = .morning
        started = nil
        alarm = nil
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

    /// Forgets every night and stops anything running (account deletion).
    public func eraseAll() {
        listener.stop()
        alarmer.silence()
        state = .idle
        started = nil
        alarm = nil
        slices = []
        finished = nil
        book.keepInProgress(nil)
        book.eraseAll()
    }

    private func saveProgress() {
        guard let started else { return }
        slicesSaved = slices.count
        let end = slices.last.map { $0.start.addingTimeInterval(SleepEpoch.seconds) } ?? now()
        book.keepInProgress(SleepNight(id: nightID, start: started, end: end, epochs: slices, alarmRang: rangAt))
    }
}
