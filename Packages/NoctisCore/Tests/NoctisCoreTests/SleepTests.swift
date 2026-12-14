import Foundation
import XCTest
@testable import NoctisCore

final class SleepTests: XCTestCase {
    private var utc: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }

    private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        utc.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func testInsightsAcrossMidnightAndMissingDays() {
        let dates = [date(1, 23, 55), date(3, 0, 5), date(4, 0, 25)]
        XCTAssertEqual(SleepInsights.variation(dates, calendar: utc), 15)
        XCTAssertNil(SleepInsights.variation([dates[0]], calendar: utc))
        let history = [1, 4, 8, 9].map { SampleSleep.night(endingOn: date($0, 8), calendar: utc, seed: UInt64($0)) }
        let period = SleepInsights.period(history + [history[2]], ending: date(8, 12), days: 7, calendar: utc)
        XCTAssertEqual(period.map(\.id), [history[1].id, history[2].id])
        XCTAssertNil(SleepInsights.comparison(history[1], history: history, calendar: utc))
        XCTAssertNotNil(SleepInsights.comparison(history[2], history: history, calendar: utc))
    }

    func testControlSnapshotAndOlderFirmware() {
        let state = RemoteState(json: ["bedside": true, "confirmed": 1_798_000_000, "brightness": 55,
                                       "volume": 0, "display": 2])
        XCTAssertEqual(state.brightness, 55)
        XCTAssertEqual(state.volume, 0)
        XCTAssertEqual(state.display, 2)
        XCTAssertEqual(state.confirmed, Date(timeIntervalSince1970: 1_798_000_000))
        XCTAssertNil(RemoteState(json: ["bedside": true]).brightness)
    }

    // MARK: Sound to slices

    func testAQuietRoomMakesQuietSlices() {
        var b = EpochBuilder()
        let t0 = date(12, 23)
        var out: [SleepEpoch] = []
        for i in 0..<650 { out += b.add(level: -52 + Double(i % 3) * 0.3, at: t0.addingTimeInterval(Double(i) / 10)) }
        XCTAssertEqual(out.count, 2, "65 seconds of readings close two whole slices")
        XCTAssertEqual(out.map(\.movements), [0, 0])
        XCTAssertLessThan(out[0].level, 2, "a steady hum is the room's quiet, not loudness")
        XCTAssertEqual(out[1].start, t0.addingTimeInterval(30))
    }

    func testShortBurstsAreMovementsAndLongOnesAreNot() {
        var b = EpochBuilder()
        let t0 = date(12, 23)
        var out: [SleepEpoch] = []
        var t = t0
        func feed(_ db: Double, seconds: Double) {
            for _ in 0..<Int(seconds * 10) { out += b.add(level: db, at: t); t = t.addingTimeInterval(0.1) }
        }
        feed(-55, seconds: 10)       // learn the room
        feed(-40, seconds: 0.6)      // a turn
        feed(-55, seconds: 3)
        feed(-42, seconds: 0.8)      // another
        feed(-55, seconds: 3)
        feed(-38, seconds: 8)        // a car passing: too long to be a body
        feed(-55, seconds: 30)
        XCTAssertGreaterThanOrEqual(out.count, 1)
        XCTAssertEqual(out.reduce(0) { $0 + $1.movements }, 2)
    }

    func testRecognisedSoundsLandInTheirSlice() {
        var b = EpochBuilder()
        let t0 = date(12, 23)
        _ = b.add(level: -50, at: t0)
        b.heard(.snoring)
        b.heard(.snoring)
        let closed = b.add(level: -50, at: t0.addingTimeInterval(31))
        XCTAssertEqual(closed.first?.sounds, [.snoring])
        XCTAssertEqual(b.finish()?.sounds, [], "the next slice starts clean")
    }

    func testAGapInListeningStillClosesEverySlice() {
        var b = EpochBuilder()
        let t0 = date(12, 23)
        _ = b.add(level: -50, at: t0)
        let closed = b.add(level: -50, at: t0.addingTimeInterval(95))
        XCTAssertEqual(closed.count, 3)
    }

    // MARK: Slices to phases

    private func night(minutes: Int, from start: Date, _ shape: (Int) -> SleepEpoch) -> [SleepEpoch] {
        (0..<(minutes * 2)).map { i in
            var e = shape(i)
            e.start = start.addingTimeInterval(Double(i) * 30)
            return e
        }
    }

    func testAStillNightIsAllSleepWithEveryPhase() {
        let epochs = night(minutes: 8 * 60, from: date(12, 23)) { i in
            // A small twitch now and then, so dream sleep has something to go on.
            SleepEpoch(start: .distantPast, level: 3, movements: i % 37 == 0 ? 1 : 0)
        }
        let stages = SleepStager.stages(for: epochs)
        XCTAssertEqual(stages.count, epochs.count)
        XCTAssertTrue(stages.contains(.deep))
        XCTAssertTrue(stages.contains(.rem))
        XCTAssertTrue(stages.contains(.light))
        XCTAssertFalse(stages[0..<120].contains(.rem), "no dream sleep in the first hour")
        let deepFirstHalf = stages[0..<480].filter { $0 == .deep }.count
        let deepSecondHalf = stages[480...].filter { $0 == .deep }.count
        XCTAssertGreaterThan(deepFirstHalf, deepSecondHalf, "deep sleep comes early")
        let remFirstHalf = stages[0..<480].filter { $0 == .rem }.count
        let remSecondHalf = stages[480...].filter { $0 == .rem }.count
        XCTAssertGreaterThan(remSecondHalf, remFirstHalf, "dream sleep comes late")
    }

    func testRestlessnessBeforeSleepIsAwake() {
        let epochs = night(minutes: 120, from: date(12, 23)) { i in
            SleepEpoch(start: .distantPast, level: 3, movements: i < 40 ? 3 : 0)
        }
        let n = SleepNight(start: date(12, 23), end: date(13, 1), epochs: epochs)
        XCTAssertEqual(n.stages[0], .awake)
        let latency = try? XCTUnwrap(n.latency)
        XCTAssertNotNil(latency)
        XCTAssertGreaterThanOrEqual(latency ?? 0, 19 * 60)
        XCTAssertLessThanOrEqual(latency ?? .infinity, 23 * 60)
    }

    func testTalkingInTheNightIsAWaking() {
        let epochs = night(minutes: 6 * 60, from: date(12, 23)) { i in
            var e = SleepEpoch(start: .distantPast, level: 3)
            if (300..<316).contains(i) { e.movements = 3; e.sounds = [.talking] }
            return e
        }
        let n = SleepNight(start: date(12, 23), end: date(13, 5), epochs: epochs)
        XCTAssertEqual(n.stages[305], .awake)
        XCTAssertEqual(n.wakings, 1)
        XCTAssertEqual(n.minutes(of: .talking), 8)
    }

    func testNoSleepAtAllSaysSo() {
        let epochs = night(minutes: 60, from: date(12, 23)) { _ in SleepEpoch(start: .distantPast, level: 10, movements: 4) }
        let n = SleepNight(start: date(12, 23), end: date(13, 0), epochs: epochs)
        XCTAssertFalse(n.hasSleep)
        XCTAssertNil(n.fellAsleep)
        XCTAssertEqual(n.asleep, 0)
        XCTAssertEqual(n.wakings, 0)
    }

    func testRunsCoverTheNightWithoutGaps() {
        let n = SampleSleep.night(endingOn: date(13, 0), calendar: utc)
        let runs = n.runs
        XCTAssertEqual(runs.first?.start, n.epochs.first?.start)
        for (a, b) in zip(runs, runs.dropFirst()) {
            XCTAssertEqual(a.end, b.start)
            XCTAssertNotEqual(a.stage, b.stage)
        }
    }

    // MARK: A night, kept

    func testANightSurvivesBeingSavedAndItsPhasesAreWorkedOutAgain() throws {
        let n = SampleSleep.night(endingOn: date(13, 0), calendar: utc)
        let data = try JSONEncoder().encode(n)
        let back = try JSONDecoder().decode(SleepNight.self, from: data)
        XCTAssertEqual(back, n)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("\"stages\""), "phases are not stored")
        XCTAssertLessThan(data.count, 60_000, "a night stays small")
    }

    func testTheSampleNightLooksLikeANight() {
        let n = SampleSleep.night(endingOn: date(13, 0), calendar: utc)
        XCTAssertTrue(n.hasSleep)
        XCTAssertGreaterThan(n.asleep, 6 * 3600)
        XCTAssertLessThan(n.asleep, 7.5 * 3600)
        for s in SleepStage.allCases { XCTAssertGreaterThan(n.duration(of: s), 0, "\(s) is missing") }
        XCTAssertGreaterThan(n.minutes(of: .snoring), 10)
        XCTAssertGreaterThanOrEqual(n.wakings, 1)
        XCTAssertEqual(n, SampleSleep.night(endingOn: date(13, 0), calendar: utc), "the same every time")
    }

    @MainActor
    func testTheBookKeepsNights() {
        let store = MemorySleepStore()
        let book = SleepBook(store: store)
        XCTAssertNil(book.latest)
        let a = SampleSleep.night(endingOn: date(12, 0), calendar: utc, seed: 1, sample: false)
        let b = SampleSleep.night(endingOn: date(13, 0), calendar: utc, seed: 2, sample: false)
        book.add(a)
        book.add(b)
        XCTAssertEqual(book.latest?.id, b.id, "newest first")
        let again = SleepBook(store: store)
        XCTAssertEqual(again.nights.map(\.id), [b.id, a.id])
        again.delete(b.id)
        XCTAssertEqual(SleepBook(store: store).nights.map(\.id), [a.id])
        again.eraseAll()
        XCTAssertTrue(SleepBook(store: store).nights.isEmpty)
    }

    @MainActor
    func testThePreviewNeverWrites() {
        let store = MemorySleepStore()
        let book = SleepBook(store: store, samples: SampleSleep.week(endingOn: date(13, 0), calendar: utc))
        XCTAssertTrue(book.showsSamples)
        XCTAssertEqual(book.nights.count, 7)
        book.add(SampleSleep.night(endingOn: date(14, 0), calendar: utc, seed: 99))
        book.keepInProgress(SampleSleep.night(endingOn: date(14, 0), calendar: utc, seed: 98))
        XCTAssertTrue(store.loadNights().isEmpty)
        XCTAssertNil(store.loadCurrent())
        let week = book.week(endingOn: date(13, 0), calendar: utc)
        XCTAssertEqual(week.count, 7)
        XCTAssertTrue(week.allSatisfy { $0.night != nil })
    }

    func testTrends() {
        let week = SampleSleep.week(endingOn: date(13, 0), calendar: utc)
        let avg = SleepTrend.averageAsleep(week)
        XCTAssertNotNil(avg)
        XCTAssertGreaterThan(SleepTrend.bedtimeSpread(week, calendar: utc) ?? 0, 5)
        XCTAssertNil(SleepTrend.averageAsleep([]))
    }

    func testDurations() {
        XCTAssertEqual(sleepDuration(45 * 60), "45 min")
        XCTAssertEqual(sleepDuration(7 * 3600), "7 h")
        XCTAssertEqual(sleepDuration(7 * 3600 + 25 * 60), "7 h 25 min")
        XCTAssertEqual(sleepDuration(29), "0 min")
    }
}
