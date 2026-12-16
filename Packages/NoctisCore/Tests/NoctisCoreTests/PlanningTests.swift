import XCTest
@testable import NoctisCore

final class PlanningTests: XCTestCase {
    let zone = TimeZone(identifier: "Europe/Chisinau")!
    func plan(_ day: String, now: String, travel: Int? = 30) -> BedtimePlan? {
        let events = [
            CalendarEvent(title:"All day",start:day + " 00:00",allDay:true),
            CalendarEvent(title:"Later",start:day + " 10:00",allDay:false),
            CalendarEvent(title:"School",start:day + " 08:30",allDay:false)
        ]
        return BedtimePlan(events:events,now:ISO8601DateFormatter().date(from:now)!,
                           zone:zone,travel:travel,preparation:45,goal:480)
    }

    func testPlanningIsPureAndUsesBoardTime() throws {
        let now = "2026-12-15T18:00:00Z"
        var state = RemoteState(alarms: [])
        state.revision = 42
        let p = try XCTUnwrap(plan("2026-12-16",now:now))
        XCTAssertEqual(p.event.title,"School")
        XCTAssertEqual(p.wake, ISO8601DateFormatter().date(from:"2026-12-16T05:15:00Z"))
        XCTAssertEqual(p.bedtime, ISO8601DateFormatter().date(from:"2026-12-15T21:15:00Z"))
        let a = p.alarm(id:"plan")
        XCTAssertEqual(a.hour,7)
        XCTAssertEqual(a.minute,15)
        XCTAssertEqual(a.date,"20261216")
        XCTAssertNil(plan("2026-12-16",now:now,travel:nil))
        XCTAssertNil(BedtimePlan.firstEvent([],now:Date(),zone:zone))
        XCTAssertEqual(state.revision,42)
        XCTAssertEqual(state.alarms,[])
    }

    func testElapsedGoalAcrossDaylightChanges() throws {
        for (day,now,bed) in [("2026-03-29","2026-03-28T15:00:00Z","2026-03-28T20:15:00Z"),
                              ("2026-10-25","2026-10-24T15:00:00Z","2026-10-24T21:15:00Z")] {
            let p = try XCTUnwrap(plan(day,now:now))
            XCTAssertEqual(p.wake.timeIntervalSince(p.bedtime),28800)
            XCTAssertEqual(p.bedtime,ISO8601DateFormatter().date(from:bed))
        }
    }

    func testConflictAndReplay() throws {
        let a = DeviceAlarm(id:"stable")
        var state = RemoteState(alarms:[a])
        state.boardZone = zone.identifier
        state.revision = 7
        state.bedside = true
        let original = try XCTUnwrap(AlarmBaseline(channel:"device",state:state))
        state.revision = 8
        state.alarms?[0].minute = 15
        let changed = try XCTUnwrap(AlarmBaseline(channel:"device",state:state))
        XCTAssertNotEqual(original,changed)
        XCTAssertFalse(changed.matches([a],datedID:nil))
        XCTAssertTrue(changed.matches(changed.alarms,datedID:nil))
        state.alarmOwner = false
        XCTAssertNil(AlarmBaseline(channel:"other",state:state))
    }
}
