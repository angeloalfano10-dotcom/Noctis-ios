import Charts
import SwiftUI
import NoctisCore

/// One night, read back as three questions, one card each: how long did I sleep, when did I sleep deeply, and what did NOCTIS
/// hear. "Estimated" sits under the numbers, on the first screen. Used for last night, any night in the list, and the morning.
struct NightReport: View {
    let night: SleepNight

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            LabeledSection("How long did I sleep?") { NightSummary(night: night) }
            if night.hasSleep {
                LabeledSection("When did I sleep deeply?") {
                    Tile {
                        VStack(alignment: .leading, spacing: 14) {
                            Hypnogram(night: night)
                            Text(Self.breakdown(night))
                                .noctis(.small, .secondary, tabular: true)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityHidden(true)       // the chart already says it
                        }
                    }
                }
            }
            LabeledSection("What did NOCTIS hear?") { sounds }
        }
    }

    /// "Deep 1 h 40 min, light 4 h, dream (REM) 1 h 10 min, awake 20 min": the phases in one line under the chart.
    static func breakdown(_ night: SleepNight) -> String {
        let parts = [SleepStage.deep, .light, .rem, .awake].compactMap { s -> String? in
            let d = night.duration(of: s)
            guard d >= 60 else { return nil }
            let name: String
            switch s {
            case .deep: name = "Deep"
            case .light: name = "light"
            case .rem: name = "dream (REM)"
            case .awake: name = "awake"
            }
            return "\(name) \(sleepDuration(d))"
        }
        guard var line = parts.first else { return "" }
        for part in parts.dropFirst() { line += ", " + part }
        return line + "."
    }

    private var sounds: some View {
        let heard = SleepSound.allCases.map { ($0, night.minutes(of: $0)) }.filter { $0.1 > 0 }
        return Tile(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                if heard.isEmpty {
                    RoomActivity(night: night).padding(18)
                } else {
                    ForEach(Array(heard.enumerated()), id: \.offset) { index, item in
                        if index > 0 { Hairline().padding(.leading, Metric.rowPadding) }
                        Text(Self.sentence(item.0, minutes: item.1))
                            .noctis(.label)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                            .padding(.horizontal, Metric.rowPadding)
                    }
                }
            }
        }
    }

    /// "Snoring for 20 minutes", "Talking for 1 minute": a plain sentence, no icon to decode.
    static func sentence(_ sound: SleepSound, minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        var parts: [String] = []
        if h > 0 { parts.append(h == 1 ? "1 hour" : "\(h) hours") }
        if m > 0 || h == 0 { parts.append(m == 1 ? "1 minute" : "\(m) minutes") }
        return "\(sound.title) for " + parts.joined(separator: " ")
    }
}

/// The answer to "How long did I sleep?": three numbers in plain words, then the small line that says they are estimates.
struct NightSummary: View {
    let night: SleepNight
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    /// The words that say what these numbers are. On the first screen of every night, beside the numbers.
    static let estimateLine = "Estimated from room sound. Not a medical measurement."

    var body: some View {
        Tile {
            VStack(alignment: .leading, spacing: 16) {
                if night.hasSleep {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(sleepDuration(shown ? night.asleep : 0) + " asleep")
                            .noctis(.big, .primary, tabular: true)
                            .contentTransition(.numericText(countsDown: false))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityLabel("Asleep for \(sleepDuration(night.asleep))")
                        Text(Self.estimateLine)
                            .noctis(.footnote, .secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(alignment: .top, spacing: 10) {
                        Fact(value: sleepDuration(night.duration(of: .deep)), title: "deep")
                        Fact(value: Self.wokeLine(night.wakings), title: nil)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Too little sleep to read").noctis(.headline)
                        Text(Self.estimateLine).noctis(.footnote, .secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text(inBedLine).noctis(.small, .secondary, tabular: true).fixedSize(horizontal: false, vertical: true)
                if let wake = night.lightWake {
                    Label {
                        Text("NOCTIS woke you at a light moment, \(wake.formatted(date: .omitted, time: .shortened)).")
                            .noctis(.small, .primary)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "sunrise.fill").foregroundStyle(Ink.accent)
                    }
                }
            }
        }
        .onAppear {
            if reduceMotion { shown = true } else { withAnimation(Pace.page.delay(0.12)) { shown = true } }
        }
    }

    static func wokeLine(_ wakings: Int) -> String {
        switch wakings {
        case 0: return "Didn’t wake up"
        case 1: return "Woke up once"
        default: return "Woke up \(wakings) times"
        }
    }

    private var inBedLine: String {
        let from = night.start.formatted(date: .omitted, time: .shortened)
        let to = night.end.formatted(date: .omitted, time: .shortened)
        return "In bed \(from) to \(to), \(sleepDuration(night.inBed))"
    }
}

/// One of the numbers under the headline: "1 h 40 min deep", "Woke up 3 times".
private struct Fact: View {
    let value: String
    let title: String?

    var body: some View {
        Text(title.map { "\(value) \($0)" } ?? value)
            .noctis(.headline, .primary, tabular: true)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension SleepNight {
    /// "Last night", "Friday night", "Monday 7 December".
    func title(now: Date, calendar: Calendar = .current) -> String {
        let morning = wakeDay(calendar: calendar)
        let today = calendar.startOfDay(for: now)
        let days = calendar.dateComponents([.day], from: morning, to: today).day ?? 0
        let evening = calendar.date(byAdding: .day, value: -1, to: morning) ?? morning
        if days <= 0 { return "Last night" }
        if days < 7 { return evening.formatted(.dateTime.weekday(.wide)) + " night" }
        return evening.formatted(.dateTime.weekday(.wide).day().month(.wide))
    }
}

/// Keep the time axis continuous even when there were no usable readings.
private struct RoomActivity: View {
    let night: SleepNight

    var body: some View {
        let bursts = night.epochs.reduce(0) { $0 + $1.movements }
        let missing = max(0, Int(night.inBed / 30) - night.epochs.count)
        VStack(alignment: .leading, spacing: 12) {
            Text("\(bursts) short sound bursts").noctis(.headline)
            Chart(night.epochs, id: \.start) { slice in
                RectangleMark(xStart: .value("Start", slice.start),
                              xEnd: .value("End", slice.start.addingTimeInterval(30)),
                              yStart: .value("Floor", 0.0),
                              yEnd: .value("Above quiet", max(0.7, slice.level)))
                    .foregroundStyle(slice.movements > 0 ? Ink.accent : Color(hex: 0x879EFF))
            }
            .chartXScale(domain: night.start...max(night.end, night.start.addingTimeInterval(30)))
            .chartYAxis(.hidden)
            .frame(height: 90)
            .accessibilityHidden(true)
            Text("Taller bars mean a louder room. Amber marks short bursts. Gaps are missing readings.")
                .noctis(.small, .secondary)
            if missing > 0 {
                Text("\(sleepDuration(Double(missing) * 30)) without readings").noctis(.small, .secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
