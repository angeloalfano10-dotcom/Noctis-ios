import Foundation
import CryptoKit

public enum DevicePhase: Int, Sendable, Codable {
    case awake, listening, thinking, speaking, ringing, sleeping, briefing, tracking
    public var label: String {
        ["Awake","Listening","Thinking","Speaking","Alarm ringing","Asleep","Morning briefing","Tracking sleep"][rawValue]
    }
    public var symbol: String {
        ["eyes","mic.fill","ellipsis","waveform","alarm.fill","moon.fill","sunrise.fill","bed.double.fill"][rawValue]
    }
}

public struct Hardware: Sendable, Equatable {
    public let clockSkew: Int?
    public let signedUpdates: Bool?
    public let firmware: String
    public let build: String
    public let uptime, signal, style, progress, birthday, occasion, briefing: Int
    public let phase: DevicePhase?
    public let note: String
    public let noteAt: Date?
    init?(_ j: JSON) {
        guard let firmware = j["firmware"].string else { return nil }
        clockSkew = j["clockSkew"].int
        signedUpdates = j["signedUpdates"].bool
        self.firmware = firmware
        build = j["build"].stringValue
        uptime = j["uptime"].int ?? 0
        signal = j["rssi"].int ?? 0
        style = min(5, max(0, j["style"].int ?? 0))
        birthday = j["birthday"].int ?? 0
        occasion = j["occasion"].int ?? 0
        briefing = j["briefing"].int ?? 0
        phase = DevicePhase(rawValue: j["mode"].int ?? -1)
        progress = j["progress"].int ?? -1
        note = j["note"].stringValue
        noteAt = j["noteAt"].double.map { Date(timeIntervalSince1970: $0) }
    }
}

public struct WakeProfile: Identifiable, Codable, Equatable, Sendable {
    public var id = UUID()
    public var title: String
    public var minutes, window, glow, tone, briefing: Int
    public var days: [Int]
    public init(_ title: String, _ minutes: Int, _ window: Int, _ glow: Int, _ tone: Int, _ briefing: Int, _ days: [Int]) {
        self.title = title; self.minutes = minutes; self.window = window
        self.glow = glow; self.tone = tone; self.briefing = briefing; self.days = days
    }
    public static let defaults = [WakeProfile("School",420,20,10,1,0,[1,2,3,4,5]),
                                  WakeProfile("Weekend",570,45,20,3,1,[6,7]),
                                  WakeProfile("Exam",390,0,5,0,2,[])]
    public var valid: Bool {
        (0..<1440).contains(minutes) && DeviceAlarm.windows.contains(window) && DeviceAlarm.lights.contains(glow)
        && DeviceAlarm.tones.indices.contains(tone) && (0...5).contains(briefing)
        && Set(days).count == days.count && days.allSatisfy { (1...7).contains($0) }
    }
    public var alarm: DeviceAlarm {
        var a = DeviceAlarm(id:"phone-routine", hour:minutes/60, minute:minutes%60, days:days, window:window)
        a.sunrise = glow; a.tone = tone
        return a
    }
}

public struct Ritual: Codable, Sendable, Equatable {
    public var goal = 480
    public var settle = 15
    public var ambience = 0
    public var ambientMinutes = 15
    public var profiles = WakeProfile.defaults
    public var speakRecap = false
    public var selected: UUID?
    public var learn = false
    public var starts = 0
    public var style = 0
    public var birthday = 0
    public var occasion = 0
    public init() {}
    public func bedtime(for alarm: Date, history: [SleepNight]) -> (date: Date, latency: Int) {
        let samples = history.prefix(14).filter(\.hasSleep).compactMap(\.latency).filter { (0...5400).contains($0) }.sorted()
        let minutes = samples.count >= 3 ? Int((samples[samples.count/2]/60).rounded()) : settle
        return (alarm.addingTimeInterval(-Double(goal + minutes)*60), minutes)
    }
}

public enum SleepLetter {
    public static func text(_ history: [SleepNight], at now: Date, calendar: Calendar = .current) -> String? {
        let back = calendar.component(.weekday, from: now) - 1
        guard let sunday = calendar.date(byAdding:.day,value:-back,to:now),
              let prior = calendar.date(byAdding:.day,value:-7,to:sunday) else { return nil }
        let current = SleepInsights.period(history,ending:sunday,days:7,calendar:calendar)
        let previous = SleepInsights.period(history,ending:prior,days:7,calendar:calendar)
        guard let average = SleepTrend.averageAsleep(current) else { return nil }
        var lines = ["Week ending " + sunday.formatted(date:.abbreviated,time:.omitted),
                     "You averaged \(sleepDuration(average)) asleep across \(current.count) of 7 nights."]
        if current.count >= 3, previous.count >= 3, let past = SleepTrend.averageAsleep(previous) {
            let change = Int(((average-past)/60).rounded())
            lines.append(change == 0 ? "Your average held steady." :
                         "That’s \(abs(change)) min \(change > 0 ? "more" : "less") than the week before.")
        }
        if let delta = SleepInsights.variation(current.compactMap(\.fellAsleep),calendar:calendar) {
            lines.append("Your estimated sleep onset shifted by \(delta) min on average between recorded nights.")
        }
        return lines.joined(separator:"\n\n")
    }
}

/// A portable private archive. Credentials, device identity, raw HealthKit data and permissions never enter it.
public struct CompanionArchive: Codable, Sendable {
    public let ritual: Ritual
    public let ai: AiSettings
    public let place: Place?
    public let nights: [SleepNight]
    public let owner: String?
    public let created: Date
    public init(local: LocalData, nights: [SleepNight], owner: String? = nil) {
        self.owner = owner
        ritual = local.ritual; ai = local.ai; place = local.place; self.nights = nights; created = Date()
    }
    public static func recoveryKey() -> String {
        SymmetricKey(size:.bits256).withUnsafeBytes { Data($0).base64EncodedString() }
    }
    private static func key(_ string: String) throws -> SymmetricKey {
        guard let data = Data(base64Encoded:string.trimmingCharacters(in:.whitespacesAndNewlines)), data.count == 32
        else { throw BridgeError.unreadable }
        return SymmetricKey(data:data)
    }
    private static let tag = Data("NOCTIS-BACKUP-1".utf8)
    public func seal(_ code: String) throws -> Data {
        guard let data = try AES.GCM.seal(JSONEncoder().encode(self),using:Self.key(code),authenticating:Self.tag).combined
        else { throw BridgeError.unreadable }
        return data
    }
    public static func open(_ data: Data, code: String) throws -> Self {
        guard data.count <= 64*1024*1024 else { throw BridgeError.tooLarge }
        let plain = try AES.GCM.open(AES.GCM.SealedBox(combined:data),using:key(code),authenticating:tag)
        let result = try JSONDecoder().decode(Self.self,from:plain)
        guard result.nights.count<=90, Set(result.nights.map(\.id)).count == result.nights.count,
              result.nights.allSatisfy({ !$0.sample && $0.start <= $0.end && $0.epochs.count <= 10000 }),
              Set(result.ritual.profiles.map(\.id)).count == result.ritual.profiles.count,
              result.ritual.profiles.count == 3, result.ritual.profiles.allSatisfy(\.valid),
              (240...720).contains(result.ritual.goal), (0...90).contains(result.ritual.settle),
              (0...2).contains(result.ritual.ambience), (1...60).contains(result.ritual.ambientMinutes)
        else { throw BridgeError.unreadable }
        return result
    }
}

public enum WatchSleep {
    public static func duration(_ spans: [DateInterval], during night: DateInterval) -> TimeInterval {
        let clipped = spans.compactMap { $0.intersection(with:night) }.sorted { $0.start < $1.start }
        var end = night.start, total = 0.0
        for span in clipped {
            total += max(0,span.end.timeIntervalSince(max(end,span.start)))
            end = max(end,span.end)
        }
        return total
    }
}
