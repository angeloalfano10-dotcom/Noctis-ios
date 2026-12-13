import XCTest
@testable import NoctisCore

@MainActor
private final class FakeListener: SleepListening {
    var access: MicrophoneAccess = .allowed
    var grants = true
    var fails = false
    var level: (@MainActor (Double) -> Void)?
    var sound: (@MainActor (SleepSound) -> Void)?
    var starts = 0
    var stops = 0

    func requestAccess() async -> Bool {
        access = grants ? .allowed : .refused
        return grants
    }

    func start(level: @escaping @MainActor (Double) -> Void, sound: @escaping @MainActor (SleepSound) -> Void) throws {
        if fails { throw CocoaError(.featureUnsupported) }
        self.level = level
        self.sound = sound
        starts += 1
    }

    func stop() {
        stops += 1
        level = nil
        sound = nil
    }
}

@MainActor
private final class FakeAlarm: WakeAlarming {
    var armed: [Date] = []
    var rings = 0
    var silenced = 0

    func requestAccess() async -> Bool { true }
    func arm(at date: Date) async { armed.append(date) }
    func ring() async { rings += 1 }
    func silence() { silenced += 1 }
}

/// A clock the test moves by hand.
@MainActor
private final class Clock {
    var now: Date
    init(_ now: Date) { self.now = now }
}

final class SleepSessionTests: XCTestCase {
    private var utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        utc.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    @MainActor
    private func make(plan: WakePlan, at start: Date, store: MemorySleepStore = MemorySleepStore())
        -> (SleepSession, FakeListener, FakeAlarm, Clock) {
        let clock = Clock(start)
        let book = SleepBook(store: store)
        book.setPlan(plan)
        let listener = FakeListener()
        let alarm = FakeAlarm()
        let session = SleepSession(book: book, listener: listener, alarm: alarm, now: { clock.now })
        return (session, listener, alarm, clock)
    }

    /// Feeds ten quiet readings a second (with a rustle now and then when `stirring`) for a number of seconds.
    @MainActor
    private func feed(_ listener: FakeListener, _ clock: Clock, seconds: Int, stirring: Bool = false) {
        for tenth in 0..<(seconds * 10) {
            clock.now = clock.now.addingTimeInterval(0.1)
            var db = -62.0
            if stirring, tenth % 100 < 8 { db = -40 }       // a 0.8 s rustle every ten seconds
            listener.level?(db)
        }
    }

    /// Lets the little tasks the session starts (ringing, setting the snooze) run.
    @MainActor
    private func settle() async {
        for _ in 0..<20 { await Task.yield() }
    }

    @MainActor
    func testANightRingsAtALightMomentInsideTheWindowAndIsKept() async {
        var plan = WakePlan(hour: 7, minute: 0, window: 30)
        plan.on = true
        let (session, listener, alarm, clock) = make(plan: plan, at: date(12, 23, 0))
        await session.start()
        XCTAssertEqual(session.state, .tracking)
        // The plan's time is read in the phone's own calendar.
        XCTAssertEqual(alarm.armed, [plan.next(after: date(12, 23, 0))])
        XCTAssertEqual(session.alarm, plan.next(after: date(12, 23, 0)))

        guard let wake = session.alarm else { return XCTFail("no alarm") }
        // Quiet until just inside the window: no ring.
        clock.now = wake.addingTimeInterval(-31 * 60 - 120)
        feed(listener, clock, seconds: 60)
        XCTAssertEqual(session.state, .tracking)
        // Stirring inside the window rings.
        clock.now = wake.addingTimeInterval(-20 * 60)
        feed(listener, clock, seconds: 70, stirring: true)
        XCTAssertEqual(session.state, .ringing)
        XCTAssertGreaterThan(listener.stops, 0, "the microphone stops while the alarm rings")
        await settle()
        XCTAssertEqual(alarm.rings, 1)

        session.wakeUp()
        XCTAssertEqual(session.state, .morning)
        XCTAssertNotNil(session.finished?.alarmRang)
        XCTAssertEqual(session.book.nights.count, 1, "the night is kept")
        session.closeMorning()
        XCTAssertEqual(session.state, .idle)
    }

    @MainActor
    func testAtTheTimeItRingsWhateverThePhase() async {
        let plan = WakePlan(hour: 7, minute: 0, window: 30)
        let (session, listener, _, clock) = make(plan: plan, at: date(12, 23, 0))
        await session.start()
        guard let wake = session.alarm else { return XCTFail("no alarm") }
        clock.now = wake.addingTimeInterval(-10)
        feed(listener, clock, seconds: 5)
        XCTAssertEqual(session.state, .tracking)
        clock.now = wake.addingTimeInterval(1)
        session.tick()
        XCTAssertEqual(session.state, .ringing, "the clock alone rings it, even with the microphone quiet")
    }

    @MainActor
    func testSnoozeListensAgainAndRingsNineMinutesLater() async {
        let plan = WakePlan(hour: 7, minute: 0, window: 0)
        let (session, listener, alarm, clock) = make(plan: plan, at: date(12, 23, 0))
        await session.start()
        guard let wake = session.alarm else { return XCTFail("no alarm") }
        clock.now = wake.addingTimeInterval(1)
        session.tick()
        XCTAssertEqual(session.state, .ringing)
        session.snooze()
        XCTAssertEqual(session.state, .tracking)
        XCTAssertEqual(listener.starts, 2)
        XCTAssertEqual(session.alarm, clock.now.addingTimeInterval(9 * 60))
        await settle()
        XCTAssertEqual(alarm.armed.last, session.alarm)
        // Stirring doesn't ring a snooze early.
        feed(listener, clock, seconds: 70, stirring: true)
        XCTAssertEqual(session.state, .tracking)
        clock.now = clock.now.addingTimeInterval(9 * 60)
        session.tick()
        XCTAssertEqual(session.state, .ringing)
        XCTAssertEqual(session.snoozes, 1)
    }

    @MainActor
    func testWithoutAnAlarmItOnlyListens() async {
        let plan = WakePlan(hour: 7, minute: 0, window: 30, on: false)
        let (session, listener, alarm, clock) = make(plan: plan, at: date(12, 23, 0))
        await session.start()
        XCTAssertNil(session.alarm)
        XCTAssertTrue(alarm.armed.isEmpty)
        clock.now = date(13, 9, 0)
        feed(listener, clock, seconds: 40, stirring: true)
        session.tick()
        XCTAssertEqual(session.state, .tracking)
    }

    @MainActor
    func testAMicrophoneThatIsOffIsSaidPlainlyAndNothingStarts() async {
        let (session, listener, alarm, _) = make(plan: WakePlan(), at: date(12, 23, 0))
        listener.access = .notAsked
        listener.grants = false
        await session.start()
        XCTAssertEqual(session.state, .idle)
        XCTAssertEqual(session.problem, .microphoneOff)
        XCTAssertTrue(alarm.armed.isEmpty, "no alarm is set for a night that didn't start")

        listener.access = .allowed
        listener.fails = true
        await session.start()
        XCTAssertEqual(session.state, .idle)
        XCTAssertEqual(session.problem, .couldNotListen)
        XCTAssertGreaterThan(alarm.silenced, 0, "the alarm set for it is taken back")
    }

    @MainActor
    func testAShortTryIsNotKept() async {
        let (session, listener, _, clock) = make(plan: WakePlan(on: false), at: date(12, 23, 0))
        await session.start()
        feed(listener, clock, seconds: 120)
        session.wakeUp()
        XCTAssertEqual(session.state, .morning)
        XCTAssertTrue(session.finishedTooShort)
        XCTAssertTrue(session.book.nights.isEmpty)
    }

    @MainActor
    func testANightInterruptedByTheAppClosingIsKeptNextTime() async {
        let store = MemorySleepStore()
        do {
            let (session, listener, _, clock) = make(plan: WakePlan(on: false), at: date(12, 23, 0), store: store)
            await session.start()
            feed(listener, clock, seconds: 20 * 60)     // twenty minutes, saved as it goes
            XCTAssertEqual(session.state, .tracking)
        }
        XCTAssertNotNil(store.loadCurrent())
        let book = SleepBook(store: store)
        let again = SleepSession(book: book, listener: FakeListener(), alarm: FakeAlarm())
        XCTAssertEqual(again.state, .idle)
        XCTAssertEqual(book.nights.count, 1, "the interrupted night is kept")
        XCTAssertNil(store.loadCurrent())
        XCTAssertGreaterThanOrEqual(book.nights[0].inBed, 15 * 60)
    }

    @MainActor
    func testErasingStopsEverythingAndForgetsTheNights() async {
        let store = MemorySleepStore(nights: [SampleSleep.night(endingOn: date(12, 0), calendar: utc, sample: false)])
        let (session, _, alarm, _) = make(plan: WakePlan(), at: date(12, 23, 0), store: store)
        await session.start()
        session.eraseAll()
        XCTAssertEqual(session.state, .idle)
        XCTAssertTrue(session.book.nights.isEmpty)
        XCTAssertTrue(store.loadNights().isEmpty)
        XCTAssertGreaterThan(alarm.silenced, 0)
    }
}
