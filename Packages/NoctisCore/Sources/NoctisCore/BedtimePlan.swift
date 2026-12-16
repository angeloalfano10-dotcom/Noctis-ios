import Foundation

/// Calendar strings are board-local. Reject missing or ambiguous local times.
public struct BedtimePlan: Equatable, Sendable {
    public let event: CalendarEvent
    public let zone: TimeZone
    public let wake, bedtime: Date
    public let travel, preparation, goal: Int

    public static func firstEvent(_ events: [CalendarEvent], now: Date, zone: TimeZone) -> CalendarEvent? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let day = Words.tomorrowKey(from: now, calendar: calendar)
        return events.filter { !$0.allDay && $0.date == day }.min { $0.start < $1.start }
    }

    public init?(events: [CalendarEvent], now: Date, zone: TimeZone, travel: Int?, preparation: Int, goal: Int) {
        guard let travel, (0...720).contains(travel), (0...720).contains(preparation),
              (1...1440).contains(goal), let first = Self.firstEvent(events, now: now, zone: zone) else { return nil }
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let parts = first.time.split(separator: ":")
        guard parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]),
              let day = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)),
              let at = cal.date(bySettingHour: h, minute: m, second: 0, of: day, matchingPolicy: .strict),
              cal.isDate(at, inSameDayAs: day), Self.unique(at, calendar: cal) else { return nil }
        let wake = at.addingTimeInterval(-Double(travel + preparation) * 60)
        guard wake > now, Self.unique(wake, calendar: cal) else { return nil }
        self.event = first
        self.zone = zone
        self.travel = travel
        self.preparation = preparation
        self.goal = goal
        self.wake = wake
        bedtime = wake.addingTimeInterval(-Double(goal) * 60)
    }

    private static func unique(_ time: Date, calendar: Calendar) -> Bool {
        let c = calendar.dateComponents([.hour,.minute], from: time)
        let day = calendar.startOfDay(for: time)
        let first = calendar.date(bySettingHour: c.hour!, minute: c.minute!, second: 0, of: day, matchingPolicy: .strict, repeatedTimePolicy: .first)
        let last = calendar.date(bySettingHour: c.hour!, minute: c.minute!, second: 0, of: day, matchingPolicy: .strict, repeatedTimePolicy: .last)
        return first == time && last == time
    }

    public func alarm(id: String) -> DeviceAlarm {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        let c = cal.dateComponents([.year,.month,.day,.hour,.minute], from: wake)
        var a = DeviceAlarm(id: id, hour: c.hour!, minute: c.minute!, days: [], window: 0)
        a.date = String(format: "%04d%02d%02d", c.year!, c.month!, c.day!)
        a.zone = zone.identifier
        return a
    }
}

public struct AlarmBaseline: Equatable, Sendable {
    public let channel: String
    public let revision: Int
    public let zone: String
    public let alarms: [DeviceAlarm]

    public init?(channel: String?, state: RemoteState?) {
        guard let channel, let state, let revision = state.revision, let zone = state.boardZone,
              let alarms = state.alarms, state.bedside, state.alarmOwner != false else { return nil }
        self.channel = channel
        self.revision = revision
        self.zone = zone
        self.alarms = alarms
    }

    func matches(_ requested: [DeviceAlarm], datedID: String?) -> Bool {
        guard requested.count == alarms.count, Set(requested.map(\.id)).count == requested.count else { return false }
        return requested.allSatisfy { a in
            guard let saved = alarms.first(where: { $0.id == a.id }) else { return false }
            return a.hour == saved.hour && a.minute == saved.minute && a.days == saved.days &&
                a.on == saved.on && a.window == saved.window && (a.tone == nil || a.tone == saved.tone) &&
                (a.sunrise == nil || a.sunrise == saved.sunrise) && (datedID != a.id || a.date == saved.date)
        }
    }
}
