import XCTest
@testable import NoctisCore

final class BedsideTests: XCTestCase {
    @MainActor
    func testMissingIntervalsAreNotQuietSleep() async throws {
        let start = Date(timeIntervalSince1970: 1800000000)
        let reply: JSON = ["start": 1800000000, "data": .string(Data([0x42, 255, 0x11]).base64EncodedString())]
        let night = try SleepSession.decodeNight(reply, id: UUID(), start: start)
        XCTAssertEqual(night.epochs.count, 2)
        XCTAssertEqual(night.epochs.first?.level, 8)
        XCTAssertEqual(night.epochs.first?.movements, 2)
        XCTAssertEqual(night.epochs.last?.start, start.addingTimeInterval(60))
        XCTAssertEqual(night.inBed, 90)
        XCTAssertNil(night.lightWake)
    }

    @MainActor
    func testDurableReportReplay() async throws {
        let store = MemorySleepStore()
        let start = Date(timeIntervalSince1970: 1800000000)
        for day in 0...1 {
            let at = start.addingTimeInterval(Double(day) * 86400)
            let id = SleepSession.reportID(channel: "deviceA", start: at)
            XCTAssertNotEqual(id, SleepSession.reportID(channel: "deviceB", start: at))
            let reply: JSON = ["start": .number(at.timeIntervalSince1970), "data": "////"]
            let report = try SleepSession.decodeNight(reply, id: id, start: at)
            XCTAssertTrue(report.epochs.isEmpty)
            XCTAssertEqual(report.inBed, 90)
            for _ in 0...2 { try SleepBook(store: store).importBoardNight(report) }
            var changed = report
            changed.end = at
            XCTAssertThrowsError(try SleepBook(store: store).importBoardNight(changed))
        }
        XCTAssertEqual(store.loadNights().map(\.start), [start.addingTimeInterval(86400), start])
    }

    func testAlarmOptions() throws {
        var alarm = DeviceAlarm()
        alarm.tone = 2
        alarm.sunrise = 5
        XCTAssertEqual(DeviceAlarm(json: alarm.json), alarm)
    }

    func testBoardDateAndSkip() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 12, day: 13)))
        var alarm = DeviceAlarm(days: [])
        alarm.date = "20261229"
        XCTAssertEqual(alarm.next(after: now, calendar: calendar), now.addingTimeInterval(16 * 86400 + 7 * 3600))
        alarm.days = [7]
        alarm.omit = "20261213"
        XCTAssertEqual(alarm.next(after: now, calendar: calendar), now.addingTimeInterval(7 * 86400 + 7 * 3600))
    }
}
