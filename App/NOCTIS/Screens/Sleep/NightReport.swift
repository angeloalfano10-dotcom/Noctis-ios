import Charts
import SwiftUI
import NoctisCore

/// Lead with estimated time asleep. Keep the two detailed charts optional.
struct NightReport: View {
    let night: SleepNight

    var overview = false
    @Environment(SleepSession.self) private var sleep
    @Environment(\.noctisNow) private var adjustNow
    @State private var timeline = false
    @State private var room = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            LabeledSection(night.title(now: adjustNow(Date()))) {
                NightSummary(night: night, insight: SleepInsights.comparison(night, history: sleep.book.nights))
            }
            if night.hasSleep {
                Tile {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Estimated time in each stage").noctis(.headline)
                        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 12) {
                            ForEach(SleepInk.order, id: \.self) { stage in
                                let seconds = stage == .awake ? max(0, night.inBed - night.asleep) : night.duration(of: stage)
                                GridRow {
                                    Text(stage.chartName).noctis(.small)
                                    ProgressView(value: min(1, seconds / max(1, night.inBed)))
                                        .tint(SleepInk.color(stage)).accessibilityHidden(true)
                                    Text(sleepDuration(seconds)).noctis(.small, .primary, tabular: true)
                                        .gridColumnAlignment(.trailing)
                                }
                            }
                        }
                        DisclosureGroup("Stage timeline", isExpanded: $timeline) {
                            Hypnogram(night: night).padding(.top, 12)
                        }
                    }
                }
            }
            DisclosureGroup("Room sounds", isExpanded: $room) { sounds.padding(.top, 10) }
                .padding(.horizontal, 4)
        }
        .onAppear { timeline = !overview }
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
    var insight: String?

    /// The words that say what these numbers are. On the first screen of every night, beside the numbers.
    static let estimateLine = "Estimated from room sound. Not a medical measurement."

    var body: some View {
        Tile {
            VStack(alignment: .leading, spacing: 16) {
                if night.hasSleep {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(sleepDuration(night.asleep) + " asleep")
                            .noctis(.big, .primary, tabular: true)
                            .contentTransition(.numericText(countsDown: false))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityLabel("Asleep for \(sleepDuration(night.asleep))")
                        Text(Self.estimateLine)
                            .noctis(.footnote, .secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let insight { Text(insight).noctis(.body) }
                    Hairline()
                    HStack {
                        Text("In bed").noctis(.small, .secondary)
                        Spacer()
                        Text(sleepDuration(night.inBed)).noctis(.headline, .primary, tabular: true)
                    }
                    HStack {
                        Text("Wake-ups").noctis(.small, .secondary)
                        Spacer()
                        Text(String(night.wakings)).noctis(.headline, .primary, tabular: true)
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
                        Image(systemName: "alarm.fill").foregroundStyle(Ink.accent)
                    }
                }
            }
        }
    }

    private var inBedLine: String {
        let from = night.start.formatted(date: .omitted, time: .shortened)
        let to = night.end.formatted(date: .omitted, time: .shortened)
        return "\(from) to \(to)"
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
