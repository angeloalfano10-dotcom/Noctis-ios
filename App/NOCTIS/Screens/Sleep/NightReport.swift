import Charts
import SwiftUI
import NoctisCore

/// One night, read back: how long you slept, how it went phase by phase, what was heard. Used for last night, for any night in
/// the list, and for the morning summary.
struct NightReport: View {
    let night: SleepNight

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            NightSummary(night: night)
            if night.hasSleep {
                LabeledSection("Phases") {
                    Tile {
                        VStack(alignment: .leading, spacing: 20) {
                            Hypnogram(night: night)
                            Hairline()
                            PhaseBreakdown(night: night)
                        }
                    }
                }
            }
            LabeledSection("Room activity") { sounds }
            Footnote("Estimated from the sound of the room: patterns, not measurements. NOCTIS is not a medical device and doesn’t diagnose or treat any sleep condition.")
        }
    }

    private var sounds: some View {
        let heard = SleepSound.allCases.map { ($0, night.minutes(of: $0)) }.filter { $0.1 > 0 }
        return Tile(padding: 0) {
            VStack(spacing: 0) {
                if heard.isEmpty {
                    RoomActivity(night: night).padding(18)
                } else {
                    ForEach(Array(heard.enumerated()), id: \.offset) { index, item in
                        if index > 0 { Hairline().padding(.leading, Metric.rowInset) }
                        HStack(spacing: 14) {
                            Image(systemName: Self.symbol(item.0))
                                .font(.title3)
                                .foregroundStyle(Ink.accent)
                                .frame(width: 30)
                                .accessibilityHidden(true)
                            Text(item.0.title).noctis(.label)
                            Spacer(minLength: 8)
                            Text(sleepDuration(Double(item.1) * 60)).noctis(.label, .secondary, tabular: true)
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, Metric.rowPadding)
                        .frame(minHeight: 52)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
        }
    }

    static func symbol(_ sound: SleepSound) -> String {
        switch sound {
        case .snoring: return "zzz"
        case .talking: return "quote.bubble"
        case .coughing: return "lungs"
        }
    }
}

/// The headline of a night: time asleep, large, with the few facts that explain it.
struct NightSummary: View {
    let night: SleepNight
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        Tile {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(night.hasSleep ? "Asleep" : "Too little sleep to read").noctis(.small, .secondary)
                    if night.hasSleep {
                        Text(sleepDuration(shown ? night.asleep : 0))
                            .noctis(.big, .primary, tabular: true)
                            .contentTransition(.numericText(countsDown: false))
                            .accessibilityLabel("Asleep for \(sleepDuration(night.asleep))")
                    }
                    Text(inBedLine).noctis(.small, .secondary).fixedSize(horizontal: false, vertical: true)
                }
                if night.hasSleep {
                    HStack(alignment: .top, spacing: 10) {
                        Fact(title: "Fell asleep", value: night.latency.map { sleepDuration(max(60, $0)) } ?? "No")
                        Fact(title: "Woke up", value: night.wakings == 1 ? "Once" : night.wakings == 0 ? "Not once" : "\(night.wakings) times")
                        Fact(title: "Dream sleep", value: sleepDuration(night.duration(of: .rem)))
                    }
                }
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
            if reduceMotion { shown = true } else { withAnimation(.easeOut(duration: 0.9).delay(0.1)) { shown = true } }
        }
    }

    private var inBedLine: String {
        let from = night.start.formatted(date: .omitted, time: .shortened)
        let to = night.end.formatted(date: .omitted, time: .shortened)
        return "In bed \(from) to \(to), \(sleepDuration(night.inBed))"
    }
}

/// A small fact under the headline: a label and a value.
private struct Fact: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).noctis(.footnote, .secondary)
            Text(value).noctis(.headline, .primary, tabular: true).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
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
