import Foundation

/// NOCTIS stores alarms, evaluates wake windows and rings independently of the phone.
///
/// On the wire (op `alarms`, and `alarms` in NOCTIS's state): `{"id": "a1", "time": "06:30", "days": [1, 2, 3, 4, 5],
/// "window": 30, "on": true}`. Days count from Monday (1) to Sunday (7); no days means once, at the next 06:30.
public struct DeviceAlarm: Equatable, Hashable, Sendable, Identifiable {
    public var id: String
    public var hour: Int
    public var minute: Int
    /// The days it rings, 1 Monday to 7 Sunday, in order. Empty: once.
    public var days: [Int]
    /// Minutes before the time in which a light moment may wake you. 0: exactly at the time.
    public var window: Int
    public var on: Bool
    public var date: String?
    public var omit: String?
    public var zone: String?
    public var tone: Int?
    public var sunrise: Int?
    public static let tones = ["Chimes", "Birds", "Rain", "Waves"]
    public static let lights = [0, 5, 10, 20]

    /// The windows on offer.
    public static let windows = [0, 10, 20, 30, 45]
    /// How many alarms NOCTIS keeps.
    public static let limit = 8

    public init(id: String = "a" + String(UInt32.random(in: 1...UInt32.max), radix: 36), hour: Int = 7, minute: Int = 0,
                days: [Int] = [1, 2, 3, 4, 5], window: Int = 30, on: Bool = true) {
        self.id = id
        self.hour = min(max(hour, 0), 23)
        self.minute = min(max(minute, 0), 59)
        self.days = Array(Set(days.filter { (1...7).contains($0) })).sorted()
        self.window = min(max(window, 0), 60)
        self.on = on
    }

    public init?(json j: JSON) {
        let parts = j["time"].stringValue.split(separator: ":")
        guard j["id"].string?.isEmpty == false, parts.count == 2, let h = Int(parts[0]), let m = Int(parts[1]),
              (0...23).contains(h), (0...59).contains(m) else { return nil }
        self.init(id: j["id"].stringValue, hour: h, minute: m, days: j["days"].arrayValue.compactMap(\.int),
                  window: j["window"].int ?? 0, on: j["on"].bool ?? true)
        date = j["date"].string
        omit = j["omit"].string
        if let n = j["tone"].int, Self.tones.indices.contains(n) { tone = n }
        if let n = j["light"].int, Self.lights.contains(n) { sunrise = n }
    }

    public var json: JSON {
        var fields: [String: JSON] = ["id": .string(id), "time": .string(String(format: "%02d:%02d", hour, minute)),
         "days": .array(days.map { .number(Double($0)) }), "window": .number(Double(window)), "on": .bool(on)]
        if let tone { fields["tone"] = .number(Double(tone)) }
        if let sunrise { fields["light"] = .number(Double(sunrise)) }
        return .object(fields)
    }

    public static func list(_ j: JSON) -> [DeviceAlarm] {
        j.arrayValue.compactMap(DeviceAlarm.init(json:))
    }

    // MARK: When

    /// The next time it rings after a moment, nil when it is off.
    public func next(after now: Date, calendar: Calendar = .current) -> Date? {
        guard on else { return nil }
        var calendar = calendar
        if let zone, let tz = TimeZone(identifier: zone) { calendar.timeZone = tz }
        let today = calendar.startOfDay(for: now)
        if days.isEmpty, let date, date.count == 8 {
            let parts = DateComponents(year: Int(date.prefix(4)), month: Int(date.dropFirst(4).prefix(2)),
                                       day: Int(date.suffix(2)), hour: hour, minute: minute)
            guard let at = calendar.date(from: parts), at > now else { return nil }
            return at
        }
        for ahead in 0...14 {
            guard let day = calendar.date(byAdding: .day, value: ahead, to: today),
                  let at = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day), at > now else { continue }
            if let omit {
                let key = String(format: "%04d%02d%02d", calendar.component(.year, from: day),
                                 calendar.component(.month, from: day), calendar.component(.day, from: day))
                if key == omit { continue }
            }
            if days.isEmpty || days.contains(Self.mondayFirst(calendar.component(.weekday, from: day))) { return at }
        }
        return nil
    }

    /// The alarm that rings next of a list, and when.
    public static func nextRing(_ alarms: [DeviceAlarm], after now: Date, calendar: Calendar = .current) -> (alarm: DeviceAlarm, at: Date)? {
        alarms.compactMap { a in a.next(after: now, calendar: calendar).map { (a, $0) } }.min { $0.1 < $1.1 }
    }

    /// The calendar's weekday (1 Sunday) as Monday-first (1 Monday, 7 Sunday).
    static func mondayFirst(_ weekday: Int) -> Int { weekday == 1 ? 7 : weekday - 1 }

    /// "Every day", "Weekdays", "Weekends", "Once", or the days: "Mon, Wed, Fri".
    public var daysText: String {
        switch days {
        case []: return "Once"
        case [1, 2, 3, 4, 5, 6, 7]: return "Every day"
        case [1, 2, 3, 4, 5]: return "Weekdays"
        case [6, 7]: return "Weekends"
        default: return days.map { Self.shortDay($0) }.joined(separator: ", ")
        }
    }

    public static func shortDay(_ day: Int) -> String {
        ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][min(max(day, 1), 7) - 1]
    }

    /// "Up to 30 min early, at a light moment", or "At the time".
    public var windowText: String {
        window == 0 ? "Exactly at the time" : "Up to \(window) min early, at a light moment"
    }
}

/// The decision made every slice of the night while an alarm's window is open.
public enum SmartWake {
    /// Whether this is a light moment: some stirring in the last minute, which is how light sleep sounds. Only the newest two
    /// slices count, and only if the newest is fresh, so an old rustle doesn't wake anyone.
    public static func isLightMoment(now: Date, recent epochs: [SleepEpoch]) -> Bool {
        let last = epochs.suffix(2)
        guard let newest = last.last, now.timeIntervalSince(newest.start) < 2 * SleepEpoch.seconds else { return false }
        let stirring = last.reduce(0) { $0 + $1.movements }
        let talking = last.contains { $0.sounds.contains(.talking) }
        return stirring >= 2 || talking
    }

    /// Whether to tell NOCTIS to wake you now: inside the window before the alarm, at a light moment.
    public static func shouldWake(now: Date, alarm: Date, window: Int, recent epochs: [SleepEpoch]) -> Bool {
        guard window > 0, now < alarm, now >= alarm.addingTimeInterval(-Double(window) * 60) else { return false }
        return isLightMoment(now: now, recent: epochs)
    }
}
