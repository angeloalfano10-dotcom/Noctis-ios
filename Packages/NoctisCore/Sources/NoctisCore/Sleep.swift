import Foundation

// Sleep, as far as a phone on the bedside table can hear it.
//
// The phone listens overnight and keeps only numbers: how loud each 30-second slice of the night was above the room's own
// quiet, how many short rustles (a body turning over) it heard, and whether it heard snoring, talking or a cough. No sound is
// kept. From those numbers the night is split into phases (awake, light, deep, dream sleep). Sound can't see the brain, so the
// phases are an estimate: movement says light or awake, long stillness early in the night says deep, stillness with small
// twitches late in a sleep cycle says dream (REM) sleep. The screens say "estimated" wherever a phase is shown.

/// A phase of sleep, as estimated from sound.
public enum SleepStage: String, Codable, Sendable, CaseIterable, Comparable {
    case awake, rem, light, deep

    /// Top of a chart is awake, bottom is deep.
    public var depth: Int {
        switch self {
        case .awake: return 0
        case .rem: return 1
        case .light: return 2
        case .deep: return 3
        }
    }

    public var title: String {
        switch self {
        case .awake: return "Awake"
        case .rem: return "Dream sleep"
        case .light: return "Light sleep"
        case .deep: return "Deep sleep"
        }
    }

    public static func < (a: SleepStage, b: SleepStage) -> Bool { a.depth < b.depth }
}

/// A sound the phone recognised during the night.
public enum SleepSound: String, Codable, Sendable, CaseIterable {
    case snoring, talking, coughing

    public var title: String {
        switch self {
        case .snoring: return "Snoring"
        case .talking: return "Talking"
        case .coughing: return "Coughing"
        }
    }
}

/// What the phone heard in one slice of the night.
public struct SleepEpoch: Codable, Equatable, Sendable {
    /// The length of every slice.
    public static let seconds: TimeInterval = 30

    public var start: Date
    /// How loud the slice was above the room's quiet, in decibels (0 is the room's own hum).
    /// Kept to a tenth of a decibel, the precision a night is saved with.
    public var level: Double { didSet { level = (level * 10).rounded() / 10 } }
    /// Short bursts of sound: a turn, a rustle of the covers.
    public var movements: Int
    /// Sounds recognised in the slice.
    public var sounds: [SleepSound]

    public init(start: Date, level: Double = 0, movements: Int = 0, sounds: [SleepSound] = []) {
        self.start = start
        self.level = (level * 10).rounded() / 10
        self.movements = movements
        self.sounds = sounds
    }

    private enum CodingKeys: String, CodingKey { case start = "t", level = "l", movements = "m", sounds = "s" }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        start = try c.decode(Date.self, forKey: .start)
        level = try c.decodeIfPresent(Double.self, forKey: .level) ?? 0
        movements = try c.decodeIfPresent(Int.self, forKey: .movements) ?? 0
        sounds = try c.decodeIfPresent([SleepSound].self, forKey: .sounds) ?? []
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(start, forKey: .start)
        try c.encode((level * 10).rounded() / 10, forKey: .level)
        if movements > 0 { try c.encode(movements, forKey: .movements) }
        if !sounds.isEmpty { try c.encode(sounds, forKey: .sounds) }
    }

    /// How much the slice says "not asleep": rustles, talking and coughs.
    var activity: Double {
        var a = Double(min(movements, 6))
        if sounds.contains(.talking) { a += 3 }
        if sounds.contains(.coughing) { a += 2 }
        return a
    }
}

// MARK: - From sound to slices

/// Turns a stream of loudness readings into 30-second slices. Feed it one reading every tenth of a second or so (the
/// loudness of that moment in dBFS, as the microphone reports it), and the sounds a classifier recognises. It learns the
/// room's own quiet as it goes, so a fan or a fridge doesn't count as movement.
public struct EpochBuilder: Sendable {
    /// How far above the room's quiet a sound must rise to count as a rustle.
    public var burstThreshold: Double = 9
    /// Bursts shorter than this are clicks, longer ones are someone talking or a car passing, not a body turning.
    public var burstMinimum: TimeInterval = 0.25
    public var burstMaximum: TimeInterval = 4

    private var sliceStart: Date?
    private var levels: [Double] = []
    private var movements = 0
    private var sounds = Set<SleepSound>()
    private var burstStart: Date?
    private var lastReading: Date?
    /// Recent quiet readings, for the room's floor.
    private var history: [Double] = []
    private var floorCache: Double?
    private var readingsSinceFloor = 0

    public init() {}

    /// The room's quiet: a low percentile of the last few minutes.
    public var floor: Double {
        floorCache ?? (history.min() ?? -60)
    }

    /// Adds one loudness reading. Returns the slices that finished, usually none and now and then one.
    public mutating func add(level db: Double, at time: Date) -> [SleepEpoch] {
        var finished: [SleepEpoch] = []
        if sliceStart == nil { sliceStart = time }
        // A gap in the readings (the phone paused listening) closes the slices it spans.
        while let start = sliceStart, time.timeIntervalSince(start) >= SleepEpoch.seconds {
            finished.append(close(at: start))
            sliceStart = start.addingTimeInterval(SleepEpoch.seconds)
        }

        let level = db.isFinite ? max(-120, min(0, db)) : -120
        remember(level)
        let above = level - floor
        levels.append(max(0, above))

        if above >= burstThreshold {
            if burstStart == nil { burstStart = time }
        } else if let began = burstStart {
            let length = time.timeIntervalSince(began)
            if length >= burstMinimum && length <= burstMaximum { movements += 1 }
            burstStart = nil
        }
        lastReading = time
        return finished
    }

    /// A sound the classifier recognised just now.
    public mutating func heard(_ sound: SleepSound) {
        sounds.insert(sound)
    }

    /// Closes the slice in progress at the end of the night.
    public mutating func finish() -> SleepEpoch? {
        guard let start = sliceStart, !levels.isEmpty else { return nil }
        let epoch = close(at: start)
        sliceStart = nil
        return epoch
    }

    private mutating func close(at start: Date) -> SleepEpoch {
        let mean = levels.isEmpty ? 0 : levels.reduce(0, +) / Double(levels.count)
        let epoch = SleepEpoch(start: start, level: mean, movements: movements,
                               sounds: SleepSound.allCases.filter { sounds.contains($0) })
        levels.removeAll(keepingCapacity: true)
        movements = 0
        sounds.removeAll()
        return epoch
    }

    private mutating func remember(_ level: Double) {
        history.append(level)
        // About five minutes at ten readings a second.
        if history.count > 3000 { history.removeFirst(history.count - 3000) }
        readingsSinceFloor += 1
        if floorCache == nil || readingsSinceFloor >= 50 {
            readingsSinceFloor = 0
            let sorted = history.sorted()
            floorCache = sorted[min(sorted.count - 1, sorted.count / 10)]
        }
    }
}

// MARK: - From slices to phases

/// Estimates the phase of each slice. Actigraphy-style: activity is smoothed over the minutes around each slice, and a
/// slice is asleep when that stays low. Inside sleep, a 90-minute cycle decides where deep and dream sleep can fall, and the
/// sound itself decides whether they did.
public enum SleepStager {
    /// The length of one sleep cycle, in slices.
    static let cycle = 180
    /// Ten minutes of quiet before sleep counts as begun.
    static let onsetRun = 20

    public static func stages(for epochs: [SleepEpoch]) -> [SleepStage] {
        let n = epochs.count
        guard n > 0 else { return [] }
        let activity = epochs.map(\.activity)

        // Smoothed activity: the minutes before a slice weigh more than the ones after it.
        let weights: [(Int, Double)] = [(-4, 0.06), (-3, 0.08), (-2, 0.12), (-1, 0.18), (0, 0.3), (1, 0.14), (2, 0.08)]
        var asleep = [Bool](repeating: false, count: n)
        for i in 0..<n {
            var s = 0.0
            for (k, w) in weights where i + k >= 0 && i + k < n { s += w * activity[i + k] }
            asleep[i] = s < 0.55
        }

        // Rescoring: a short stretch of "sleep" inside a long wake is still wake.
        var i = 0
        while i < n {
            if !asleep[i] { i += 1; continue }
            var j = i
            while j < n && asleep[j] { j += 1 }
            let before = wakeRun(endingBefore: i, asleep)
            if j - i < 4 && before >= 10 { for k in i..<j { asleep[k] = false } }
            i = j
        }

        var result = [SleepStage](repeating: .awake, count: n)
        guard let onset = firstSustainedSleep(asleep) else { return result }
        let lastSleep = asleep.lastIndex(of: true) ?? onset

        var still = 0
        for i in onset...lastSleep {
            guard asleep[i] else { result[i] = .awake; still = 0; continue }
            still = activity[i] == 0 ? still + 1 : 0
            let sinceOnset = i - onset
            let cycleIndex = sinceOnset / cycle
            let phase = Double(sinceOnset % cycle) / Double(cycle)

            // Deep sleep sits early in each cycle and fades from cycle to cycle.
            let deepEnd = max(0.2, 0.6 - 0.12 * Double(cycleIndex))
            let deepPossible = cycleIndex < 4 && phase >= 0.12 && phase <= deepEnd
            // Dream sleep closes each cycle and grows later in the night. Never in the first hour.
            let remStart = max(0.55, 0.82 - 0.07 * Double(cycleIndex))
            let remPossible = sinceOnset >= 120 && phase >= remStart

            if deepPossible && still >= 6 && epochs[i].level < 12 {
                result[i] = .deep
            } else if remPossible && activity[i] <= 1 && !epochs[i].sounds.contains(.snoring) {
                // Snoring is rare in dream sleep: the muscles that cause it are slack in other phases.
                result[i] = .rem
            } else {
                result[i] = .light
            }
        }
        return result
    }

    /// Where sleep begins: the first ten minutes in a row that are all asleep.
    static func firstSustainedSleep(_ asleep: [Bool]) -> Int? {
        var run = 0
        for (i, a) in asleep.enumerated() {
            run = a ? run + 1 : 0
            if run >= onsetRun { return i - onsetRun + 1 }
        }
        return nil
    }

    private static func wakeRun(endingBefore index: Int, _ asleep: [Bool]) -> Int {
        var count = 0
        var k = index - 1
        while k >= 0 && !asleep[k] { count += 1; k -= 1 }
        return count
    }
}

// MARK: - Waking up

/// When to wake: a time, and a window before it in which a light moment is a better moment to wake.
public struct WakePlan: Codable, Equatable, Sendable {
    public var hour: Int
    public var minute: Int
    /// Minutes before the time in which NOCTIS may wake you early, at a light moment. 0 wakes you at the time exactly.
    public var window: Int
    public var on: Bool

    public static let windows = [0, 10, 20, 30, 45]

    public init(hour: Int = 7, minute: Int = 0, window: Int = 30, on: Bool = true) {
        self.hour = hour
        self.minute = minute
        self.window = window
        self.on = on
    }

    /// The next time this plan rings after a moment: today if it is still ahead, otherwise tomorrow.
    public func next(after now: Date, calendar: Calendar = .current) -> Date {
        var parts = calendar.dateComponents([.year, .month, .day], from: now)
        parts.hour = hour
        parts.minute = minute
        parts.second = 0
        let today = calendar.date(from: parts) ?? now
        if today > now { return today }
        return calendar.date(byAdding: .day, value: 1, to: today) ?? today.addingTimeInterval(86_400)
    }

    /// "7:00", or "6:30 to 7:00" with a window.
    public func label(calendar: Calendar = .current, now: Date = Date()) -> String {
        let end = next(after: now, calendar: calendar)
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = "H:mm"
        guard window > 0 else { return f.string(from: end) }
        return "\(f.string(from: end.addingTimeInterval(-Double(window) * 60))) to \(f.string(from: end))"
    }
}

/// The decision a smart alarm makes every slice.
public enum SmartWake {
    /// Whether to ring now. Inside the window it rings at the first sign of light sleep: a rustle in the last minute or a
    /// light or awake estimate after some stirring. At the time itself it rings whatever the phase.
    public static func shouldRing(now: Date, alarm: Date, window: Int, recent epochs: [SleepEpoch]) -> Bool {
        if now >= alarm { return true }
        guard window > 0, now >= alarm.addingTimeInterval(-Double(window) * 60) else { return false }
        let last = epochs.suffix(2)
        guard let newest = last.last, now.timeIntervalSince(newest.start) < 2 * SleepEpoch.seconds else { return false }
        let stirring = last.reduce(0) { $0 + $1.movements }
        let talking = last.contains { $0.sounds.contains(.talking) }
        return stirring >= 2 || talking
    }
}

// MARK: - A night

/// One tracked night: what was heard, the phases estimated from it, and how it ended.
public struct SleepNight: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var start: Date
    public var end: Date
    public var epochs: [SleepEpoch]
    public var stages: [SleepStage]
    /// When the alarm rang, if one did.
    public var alarmRang: Date?
    /// Whether this night is invented, for the preview.
    public var sample: Bool

    public init(id: UUID = UUID(), start: Date, end: Date, epochs: [SleepEpoch], alarmRang: Date? = nil, sample: Bool = false) {
        self.id = id
        self.start = start
        self.end = end
        self.epochs = epochs
        self.stages = SleepStager.stages(for: epochs)
        self.alarmRang = alarmRang
        self.sample = sample
    }

    private enum CodingKeys: String, CodingKey { case id, start, end, epochs, stages, alarmRang, sample }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        start = try c.decode(Date.self, forKey: .start)
        end = try c.decode(Date.self, forKey: .end)
        epochs = try c.decodeIfPresent([SleepEpoch].self, forKey: .epochs) ?? []
        alarmRang = try c.decodeIfPresent(Date.self, forKey: .alarmRang)
        sample = try c.decodeIfPresent(Bool.self, forKey: .sample) ?? false
        // Phases are worked out again, so a better estimate reaches old nights too.
        stages = SleepStager.stages(for: epochs)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(start, forKey: .start)
        try c.encode(end, forKey: .end)
        try c.encode(epochs, forKey: .epochs)
        try c.encodeIfPresent(alarmRang, forKey: .alarmRang)
        if sample { try c.encode(sample, forKey: .sample) }
    }

    // MARK: What the morning shows

    private var slice: TimeInterval { SleepEpoch.seconds }

    /// The first slice of sleep.
    public var onsetIndex: Int? { stages.firstIndex { $0 != .awake } }
    public var lastSleepIndex: Int? { stages.lastIndex { $0 != .awake } }

    public var fellAsleep: Date? { onsetIndex.map { epochs[$0].start } }
    public var wokeUp: Date? { lastSleepIndex.map { epochs[$0].start.addingTimeInterval(slice) } }

    /// How long it took to fall asleep.
    public var latency: TimeInterval? { fellAsleep.map { $0.timeIntervalSince(start) } }

    public func duration(of stage: SleepStage) -> TimeInterval {
        guard let a = onsetIndex, let b = lastSleepIndex else { return stage == .awake ? end.timeIntervalSince(start) : 0 }
        return Double(stages[a...b].filter { $0 == stage }.count) * slice
    }

    public var asleep: TimeInterval {
        duration(of: .light) + duration(of: .deep) + duration(of: .rem)
    }

    public var inBed: TimeInterval { end.timeIntervalSince(start) }

    /// Times sleep was broken by two minutes or more awake.
    public var wakings: Int {
        guard let a = onsetIndex, let b = lastSleepIndex else { return 0 }
        var count = 0, run = 0
        for i in a...b {
            if stages[i] == .awake { run += 1 } else { if run >= 4 { count += 1 }; run = 0 }
        }
        return count
    }

    public func minutes(of sound: SleepSound) -> Int {
        Int((Double(epochs.filter { $0.sounds.contains(sound) }.count) * slice / 60).rounded())
    }

    /// Phases as runs, for a chart: each run is a phase with its start and end.
    public var runs: [(stage: SleepStage, start: Date, end: Date)] {
        var out: [(SleepStage, Date, Date)] = []
        for (i, s) in stages.enumerated() {
            let t = epochs[i].start
            if let last = out.last, last.0 == s {
                out[out.count - 1].2 = t.addingTimeInterval(slice)
            } else {
                out.append((s, t, t.addingTimeInterval(slice)))
            }
        }
        return out
    }

    /// Whether there was enough sleep to say anything: half an hour.
    public var hasSleep: Bool { asleep >= 30 * 60 }
}

// MARK: - Several nights

public enum SleepTrend {
    /// The average time asleep over the nights given, ignoring nights without sleep.
    public static func averageAsleep(_ nights: [SleepNight]) -> TimeInterval? {
        let real = nights.filter(\.hasSleep)
        guard !real.isEmpty else { return nil }
        return real.map(\.asleep).reduce(0, +) / Double(real.count)
    }

    /// How much the time of falling asleep varies, in minutes (the spread around the average bedtime).
    public static func bedtimeSpread(_ nights: [SleepNight], calendar: Calendar = .current) -> Double? {
        let minutes: [Double] = nights.compactMap { n in
            guard n.hasSleep, let t = n.fellAsleep else { return nil }
            let c = calendar.dateComponents([.hour, .minute], from: t)
            var m = Double((c.hour ?? 0) * 60 + (c.minute ?? 0))
            if m < 12 * 60 { m += 24 * 60 }   // after midnight counts as late, not early
            return m
        }
        guard minutes.count >= 2 else { return nil }
        let mean = minutes.reduce(0, +) / Double(minutes.count)
        let variance = minutes.map { ($0 - mean) * ($0 - mean) }.reduce(0, +) / Double(minutes.count)
        return variance.squareRoot()
    }
}

/// "7 h 25 min", "45 min".
public func sleepDuration(_ seconds: TimeInterval) -> String {
    let total = Int((seconds / 60).rounded())
    let h = total / 60, m = total % 60
    if h == 0 { return "\(m) min" }
    if m == 0 { return "\(h) h" }
    return "\(h) h \(m) min"
}
