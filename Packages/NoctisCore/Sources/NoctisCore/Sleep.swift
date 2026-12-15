import Foundation

/// A phase of sleep, reserved for legacy non-sound-only data or external sources.
/// Sound-only NOCTIS nights do not observe or claim sleep stages.
public enum SleepStage: String, Codable, Sendable, CaseIterable, Comparable {
    case awake, rem, light, deep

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

/// Room-level state for one 30-second slot of the night. Missing (`FF`) slots are never treated as quiet.
public enum RoomSampleState: String, Codable, Sendable, Equatable {
    case quiet
    case disturbed
    case missing
}

public struct RoomActivitySegment: Equatable, Sendable {
    public var state: RoomSampleState
    public var start: Date
    public var end: Date

    public init(state: RoomSampleState, start: Date, end: Date) {
        self.state = state
        self.start = start
        self.end = end
    }
}

/// A sound tag kept in legacy phone-listened reports.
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

/// One observed 30-second slice of room sound.
public struct SleepEpoch: Codable, Equatable, Sendable {
    public static let seconds: TimeInterval = 30
    /// Observed slices quieter than this threshold with zero bursts count as quiet room time.
    public static let quietLevelThreshold: Double = 10

    public var start: Date
    public var level: Double { didSet { level = (level * 10).rounded() / 10 } }
    public var movements: Int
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

    public var isQuietRoomSample: Bool {
        movements == 0
            && level < Self.quietLevelThreshold
            && !sounds.contains(.talking)
            && !sounds.contains(.coughing)
    }

    public var disturbanceContribution: Int {
        if movements > 0 { return movements }
        return isQuietRoomSample ? 0 : 1
    }

    var activity: Double {
        var a = Double(min(movements, 6))
        if sounds.contains(.talking) { a += 3 }
        if sounds.contains(.coughing) { a += 2 }
        return a
    }
}

// MARK: - From sound to slices

public struct EpochBuilder: Sendable {
    public var burstThreshold: Double = 9
    public var burstMinimum: TimeInterval = 0.25
    public var burstMaximum: TimeInterval = 4

    private var sliceStart: Date?
    private var levels: [Double] = []
    private var movements = 0
    private var sounds = Set<SleepSound>()
    private var burstStart: Date?
    private var lastReading: Date?
    private var history: [Double] = []
    private var floorCache: Double?
    private var readingsSinceFloor = 0

    public init() {}

    public var floor: Double {
        floorCache ?? (history.min() ?? -60)
    }

    public mutating func add(level db: Double, at time: Date) -> [SleepEpoch] {
        var finished: [SleepEpoch] = []
        if sliceStart == nil { sliceStart = time }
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

    public mutating func heard(_ sound: SleepSound) {
        sounds.insert(sound)
    }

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
        if history.count > 3000 { history.removeFirst(history.count - 3000) }
        readingsSinceFloor += 1
        if floorCache == nil || readingsSinceFloor >= 50 {
            readingsSinceFloor = 0
            let sorted = history.sorted()
            floorCache = sorted[min(sorted.count - 1, sorted.count / 10)]
        }
    }
}

// MARK: - Legacy stager (unused for sound-only reports)

public enum SleepStager {
    static let cycle = 180
    static let onsetRun = 20

    public static func stages(for epochs: [SleepEpoch]) -> [SleepStage] {
        let n = epochs.count
        guard n > 0 else { return [] }
        let activity = epochs.map(\.activity)
        let weights: [(Int, Double)] = [(-4, 0.06), (-3, 0.08), (-2, 0.12), (-1, 0.18), (0, 0.3), (1, 0.14), (2, 0.08)]
        var asleep = [Bool](repeating: false, count: n)
        for i in 0..<n {
            var s = 0.0
            for (k, w) in weights where i + k >= 0 && i + k < n { s += w * activity[i + k] }
            asleep[i] = s < 0.55
        }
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
        for i in onset...lastSleep {
            result[i] = asleep[i] ? .light : .awake
        }
        return result
    }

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

// MARK: - A night

/// One tracked night built from room-level samples (`epochs`), keeping missing (`FF`) slots explicit.
/// Sound-only nights label observed quiet time, disturbance counts, and missing periods without stage claims.
public struct SleepNight: Codable, Equatable, Sendable, Identifiable {
    public var id: UUID
    public var start: Date
    public var end: Date
    public var epochs: [SleepEpoch]
    public var stages: [SleepStage]
    public var lightWake: Date?
    public var sample: Bool
    public var isSoundOnly: Bool

    public init(
        id: UUID = UUID(),
        start: Date,
        end: Date,
        epochs: [SleepEpoch],
        lightWake: Date? = nil,
        sample: Bool = false,
        isSoundOnly: Bool = true
    ) {
        self.id = id
        self.start = start
        self.end = end
        self.epochs = epochs.sorted { $0.start < $1.start }
        self.isSoundOnly = isSoundOnly
        self.stages = isSoundOnly ? [] : SleepStager.stages(for: self.epochs)
        self.lightWake = lightWake
        self.sample = sample
    }

    private enum CodingKeys: String, CodingKey { case id, start, end, epochs, stages, lightWake, sample, isSoundOnly }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        start = try c.decode(Date.self, forKey: .start)
        end = try c.decode(Date.self, forKey: .end)
        epochs = (try c.decodeIfPresent([SleepEpoch].self, forKey: .epochs) ?? []).sorted { $0.start < $1.start }
        lightWake = try c.decodeIfPresent(Date.self, forKey: .lightWake)
        sample = try c.decodeIfPresent(Bool.self, forKey: .sample) ?? false
        isSoundOnly = try c.decodeIfPresent(Bool.self, forKey: .isSoundOnly) ?? true
        stages = isSoundOnly ? [] : SleepStager.stages(for: epochs)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(start, forKey: .start)
        try c.encode(end, forKey: .end)
        try c.encode(epochs, forKey: .epochs)
        try c.encodeIfPresent(lightWake, forKey: .lightWake)
        if sample { try c.encode(sample, forKey: .sample) }
        if !isSoundOnly { try c.encode(isSoundOnly, forKey: .isSoundOnly) }
    }

    // MARK: Room-level observations

    private var slice: TimeInterval { SleepEpoch.seconds }

    public var reportsStages: Bool { !isSoundOnly }

    public var inBed: TimeInterval { max(0, end.timeIntervalSince(start)) }

    public var totalSlotCount: Int {
        let spanSlots = max(0, Int((inBed / slice).rounded()))
        let maxEpochSlot = epochs.compactMap { epoch -> Int? in
            let idx = Int((epoch.start.timeIntervalSince(start) / slice).rounded())
            return idx >= 0 ? idx + 1 : nil
        }.max() ?? 0
        return max(spanSlots, maxEpochSlot)
    }

    /// Slot-aligned state across `[start, end)`. Missing (`FF`) slots stay `.missing` and never raise quiet time.
    public var slotStates: [RoomSampleState] {
        let total = totalSlotCount
        guard total > 0 else { return [] }
        var slots = [RoomSampleState](repeating: .missing, count: total)
        for epoch in epochs {
            let idx = Int((epoch.start.timeIntervalSince(start) / slice).rounded())
            guard idx >= 0, idx < total else { continue }
            let state: RoomSampleState = epoch.isQuietRoomSample ? .quiet : .disturbed
            if slots[idx] != .disturbed { slots[idx] = state }
        }
        return slots
    }

    public var observedSlotCount: Int { slotStates.filter { $0 != .missing }.count }
    public var missingSlotCount: Int { slotStates.filter { $0 == .missing }.count }
    public var quietSlotCount: Int { slotStates.filter { $0 == .quiet }.count }

    public var observedDuration: TimeInterval { Double(observedSlotCount) * slice }
    public var missingDuration: TimeInterval { Double(missingSlotCount) * slice }
    /// Total observed quiet time; missing (`FF`) intervals never contribute to quiet time.
    public var observedQuietTime: TimeInterval { Double(quietSlotCount) * slice }

    /// Total sound disturbances (bursts plus non-quiet room slices) deduplicated per 30-second slot.
    public var disturbanceCount: Int {
        var perSlot: [Int: Int] = [:]
        let total = totalSlotCount
        for epoch in epochs {
            let idx = Int((epoch.start.timeIntervalSince(start) / slice).rounded())
            guard idx >= 0, total == 0 || idx < total else { continue }
            perSlot[idx] = max(perSlot[idx] ?? 0, epoch.disturbanceContribution)
        }
        return perSlot.values.reduce(0, +)
    }

    /// Contiguous segments of `.quiet`, `.disturbed`, and `.missing` across the tracked span.
    public var roomRuns: [RoomActivitySegment] {
        let slots = slotStates
        guard !slots.isEmpty else { return [] }
        var out: [RoomActivitySegment] = []
        var runStart = 0
        for i in 1..<slots.count {
            if slots[i] != slots[runStart] {
                out.append(RoomActivitySegment(
                    state: slots[runStart],
                    start: start.addingTimeInterval(Double(runStart) * slice),
                    end: start.addingTimeInterval(Double(i) * slice)
                ))
                runStart = i
            }
        }
        out.append(RoomActivitySegment(
            state: slots[runStart],
            start: start.addingTimeInterval(Double(runStart) * slice),
            end: start.addingTimeInterval(Double(slots.count) * slice)
        ))
        return out
    }

    public var missingPeriods: [(start: Date, end: Date)] {
        roomRuns.filter { $0.state == .missing }.map { ($0.start, $0.end) }
    }

    public var hasObservedData: Bool { observedSlotCount >= 20 }

    public var firstSustainedQuietIndex: Int? {
        let slots = slotStates
        var run = 0
        for (i, state) in slots.enumerated() {
            run = (state == .quiet) ? run + 1 : 0
            if run >= SleepStager.onsetRun { return i - SleepStager.onsetRun + 1 }
        }
        return nil
    }

    public var lastQuietIndex: Int? {
        slotStates.lastIndex(of: .quiet)
    }

    public var fellAsleep: Date? {
        guard let onset = firstSustainedQuietIndex else { return nil }
        return start.addingTimeInterval(Double(onset) * slice)
    }

    public var wokeUp: Date? {
        guard firstSustainedQuietIndex != nil, let last = lastQuietIndex else { return nil }
        return start.addingTimeInterval(Double(last + 1) * slice)
    }

    public var latency: TimeInterval? {
        fellAsleep.map { max(0, $0.timeIntervalSince(start)) }
    }

    public func duration(of stage: SleepStage) -> TimeInterval {
        if isSoundOnly {
            switch stage {
            case .deep, .rem: return 0
            case .light: return hasSleep ? observedQuietTime : 0
            case .awake: return max(0, observedDuration - (hasSleep ? observedQuietTime : 0))
            }
        }
        guard let a = stages.firstIndex(where: { $0 != .awake }),
              let b = stages.lastIndex(where: { $0 != .awake }) else {
            return stage == .awake ? observedDuration : 0
        }
        return Double(stages[a...b].filter { $0 == stage }.count) * slice
    }

    /// Estimated sleep/rest time from observed quiet samples; missing (`FF`) slices are excluded.
    public var asleep: TimeInterval {
        guard hasObservedData, observedQuietTime >= 30 * 60 else { return 0 }
        return observedQuietTime
    }

    /// Number of sustained sound disturbances (2+ minutes) between first and last quiet stretch.
    public var wakings: Int {
        guard let a = firstSustainedQuietIndex, let b = lastQuietIndex, a <= b else { return 0 }
        let slots = slotStates
        var count = 0
        var run = 0
        for i in a...b {
            if slots[i] == .disturbed {
                run += 1
            } else {
                if run >= 4 { count += 1 }
                run = 0
            }
        }
        if run >= 4 { count += 1 }
        return count
    }

    public func minutes(of sound: SleepSound) -> Int {
        Int((Double(epochs.filter { $0.sounds.contains(sound) }.count) * slice / 60).rounded())
    }

    public var runs: [(stage: SleepStage, start: Date, end: Date)] {
        guard !isSoundOnly else { return [] }
        var out: [(SleepStage, Date, Date)] = []
        for (i, s) in stages.enumerated() {
            let t = epochs[i].start
            if let last = out.last, last.0 == s, abs(t.timeIntervalSince(last.2)) < 1 {
                out[out.count - 1].2 = t.addingTimeInterval(slice)
            } else {
                out.append((s, t, t.addingTimeInterval(slice)))
            }
        }
        return out
    }

    public var hasSleep: Bool { hasObservedData && observedQuietTime >= 30 * 60 }
    public var isValidForReview: Bool { hasSleep }
}

// MARK: - Several nights

public enum SleepTrend {
    public static func averageAsleep(_ nights: [SleepNight]) -> TimeInterval? {
        let real = nights.filter(\.isValidForReview)
        guard !real.isEmpty else { return nil }
        return real.map(\.observedQuietTime).reduce(0, +) / Double(real.count)
    }

    public static func bedtimeSpread(_ nights: [SleepNight], calendar: Calendar = .current) -> Double? {
        let minutes: [Double] = nights.compactMap { n in
            guard n.isValidForReview else { return nil }
            let t = n.fellAsleep ?? n.start
            let c = calendar.dateComponents([.hour, .minute], from: t)
            var m = Double((c.hour ?? 0) * 60 + (c.minute ?? 0))
            if m < 12 * 60 { m += 24 * 60 }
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
    let total = Int((max(0, seconds) / 60).rounded())
    let h = total / 60, m = total % 60
    if h == 0 { return "\(m) min" }
    if m == 0 { return "\(h) h" }
    return "\(h) h \(m) min"
}
