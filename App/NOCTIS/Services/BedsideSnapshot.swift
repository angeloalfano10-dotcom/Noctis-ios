import Foundation
#if os(iOS)
import ActivityKit
#endif

struct BedsideSnapshot: Codable, Hashable {
    static let group = "group.tech.offhours.noctis"
    static let key = "bedside.summary"
    var alarm: Date?
    var checked: Date?
    var started: Date?
    var sleepMinutes: Int?
    var wakeDate: Date?
    var offline = false
    var enabled = false
    var activity: String?
    var windDown: Date?
    var contact: Date?

    func alarmLabel(at now: Date) -> String {
        guard enabled, checked != nil else { return "Check iPhone" }
        guard let alarm else { return "No alarm" }
        guard alarm > now else { return "Refresh alarm" }
        return alarm.formatted(.dateTime.weekday(.abbreviated).hour().minute())
    }

    static func decode(_ data: Data?) -> Self {
        guard let data, let state = try? JSONDecoder().decode(Self.self, from: data) else { return Self() }
        return state
    }
}

#if os(iOS)
struct NightActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var alarm: Date?
    }
    let started: Date
}
#endif
