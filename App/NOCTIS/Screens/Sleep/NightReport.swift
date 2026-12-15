import Charts
import SwiftUI
import NoctisCore

/// One night, framed honestly from room-level samples: observed quiet time, disturbances, and any missing periods.
struct NightReport: View {
    let night: SleepNight

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            LabeledSection("Estimated sleep") { NightSummary(night: night) }
            if night.totalSlotCount > 0 {
                LabeledSection("Room sound through the night") {
                    Tile {
                        VStack(alignment: .leading, spacing: 14) {
                            RoomSoundChart(night: night)
                            Text(Self.breakdown(night))
                                .noctis(.small, .secondary, tabular: true)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
            LabeledSection("What did NOCTIS hear?") { sounds }
        }
    }

    /// Plain one-line summary beneath the room timeline. Missing intervals are never grouped into quiet time.
    static func breakdown(_ night: SleepNight) -> String {
        guard night.hasObservedData else {
            return "All readings missing (\(sleepDuration(night.missingDuration))). Not counted as sleep."
        }
        var parts = [
            "Observed quiet \(sleepDuration(night.observedQuietTime))",
            disturbanceLabel(night.disturbanceCount),
        ]
        if night.missingDuration >= 30 {
            parts.append("missing \(sleepDuration(night.missingDuration))")
        }
        return parts.joined(separator: ", ") + "."
    }

    static func disturbanceLabel(_ count: Int) -> String {
        switch count {
        case 0: return "no disturbances"
        case 1: return "1 disturbance"
        default: return "\(count) disturbances"
        }
    }

    private var sounds: some View {
        let heard = SleepSound.allCases.map { ($0, night.minutes(of: $0)) }.filter { $0.1 > 0 }
        return Tile(padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                RoomActivity(night: night).padding(18)
                if !heard.isEmpty {
                    Hairline().padding(.leading, Metric.rowPadding)
                    Text("Legacy sound labels")
                        .noctis(.footnote, .secondary)
                        .padding(.horizontal, Metric.rowPadding)
                        .padding(.top, 12)
                        .padding(.bottom, 4)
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

    /// Legacy formatted tag description so older imported reports remain readable.
    static func sentence(_ sound: SleepSound, minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        var parts: [String] = []
        if h > 0 { parts.append(h == 1 ? "1 hour" : "\(h) hours") }
        if m > 0 || h == 0 { parts.append(m == 1 ? "1 minute" : "\(m) minutes") }
        return "\(sound.title) for " + parts.joined(separator: " ")
    }
}

/// Summary card showing observed quiet time, disturbance count, and explicit missing duration.
struct NightSummary: View {
    let night: SleepNight
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    static let estimateLine = "Estimated from room sound alone. Missing periods never add to quiet time. Not a medical measurement."

    var body: some View {
        Tile {
            VStack(alignment: .leading, spacing: 16) {
                if night.hasSleep {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(sleepDuration(shown ? night.observedQuietTime : 0) + " quiet")
                            .noctis(.big, .primary, tabular: true)
                            .contentTransition(.numericText(countsDown: false))
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityLabel("Observed quiet time \(sleepDuration(night.observedQuietTime))")
                        Text(Self.estimateLine)
                            .noctis(.footnote, .secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(alignment: .top, spacing: 10) {
                        Fact(value: Self.disturbanceSummary(night.disturbanceCount), title: nil)
                        if night.missingDuration >= 30 {
                            Fact(value: sleepDuration(night.missingDuration), title: "missing")
                        } else {
                            Fact(value: Self.wokeLine(night.wakings), title: nil)
                        }
                    }
                } else if night.hasObservedData {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Too little quiet time to estimate")
                            .noctis(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(Self.estimateLine)
                            .noctis(.footnote, .secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(alignment: .top, spacing: 10) {
                        Fact(value: Self.disturbanceSummary(night.disturbanceCount), title: nil)
                        if night.missingDuration >= 30 {
                            Fact(value: sleepDuration(night.missingDuration), title: "missing")
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("No usable room readings")
                            .noctis(.headline)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("All \(sleepDuration(night.missingDuration)) of this session arrived as missing samples, so NOCTIS did not estimate sleep.")
                            .noctis(.footnote, .secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text(inBedLine).noctis(.small, .secondary, tabular: true).fixedSize(horizontal: false, vertical: true)
                if let wake = night.lightWake {
                    Label {
                        Text("NOCTIS woke you during a stirring moment at \(wake.formatted(date: .omitted, time: .shortened)).")
                            .noctis(.small, .primary)
                            .fixedSize(horizontal: false, vertical: true)
                    } icon: {
                        Image(systemName: "alarm.fill").foregroundStyle(Ink.accent)
                    }
                }
            }
        }
        .onAppear {
            if reduceMotion { shown = true } else { withAnimation(Pace.page.delay(0.12)) { shown = true } }
        }
    }

    static func disturbanceSummary(_ count: Int) -> String {
        switch count {
        case 0: return "No disturbances"
        case 1: return "1 disturbance"
        default: return "\(count) disturbances"
        }
    }

    static func wokeLine(_ wakings: Int) -> String {
        switch wakings {
        case 0: return "No sustained stirring"
        case 1: return "Stirred once"
        default: return "Stirred \(wakings) times"
        }
    }

    private var inBedLine: String {
        let from = night.start.formatted(date: .omitted, time: .shortened)
        let to = night.end.formatted(date: .omitted, time: .shortened)
        return "Session \(from) to \(to), \(sleepDuration(night.inBed))"
    }
}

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

/// Room-level amplitude and disturbance bursts, leaving explicit gaps for missing (`0xFF`) readings.
private struct RoomActivity: View {
    let night: SleepNight

    var body: some View {
        let disturbances = night.disturbanceCount
        let missing = night.missingPeriods
        VStack(alignment: .leading, spacing: 12) {
            Text(NightSummary.disturbanceSummary(disturbances)).noctis(.headline)
            if !night.epochs.isEmpty {
                Chart(night.epochs, id: \.start) { slice in
                    RectangleMark(
                        xStart: .value("Start", slice.start),
                        xEnd: .value("End", slice.start.addingTimeInterval(SleepEpoch.seconds)),
                        yStart: .value("Floor", 0.0),
                        yEnd: .value("Room level", max(0.7, slice.level))
                    )
                    .foregroundStyle(slice.isQuietRoomSample ? SleepInk.room(.quiet) : SleepInk.room(.disturbed))
                }
                .chartXScale(domain: night.start...max(night.end, night.start.addingTimeInterval(SleepEpoch.seconds)))
                .chartYAxis(.hidden)
                .frame(height: 90)
                .accessibilityHidden(true)
            }
            Text("Taller bars mark louder room samples. Amber marks short sound bursts. Gaps show missing readings.")
                .noctis(.small, .secondary)
                .fixedSize(horizontal: false, vertical: true)
            if !missing.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(sleepDuration(night.missingDuration)) without readings:")
                        .noctis(.small, .secondary, tabular: true)
                    ForEach(Array(missing.prefix(4).enumerated()), id: \.offset) { _, span in
                        let from = span.start.formatted(date: .omitted, time: .shortened)
                        let to = span.end.formatted(date: .omitted, time: .shortened)
                        Text("Missing \(from) to \(to) (\(sleepDuration(span.end.timeIntervalSince(span.start))))")
                            .noctis(.footnote, .tertiary, tabular: true)
                    }
                    if missing.count > 4 {
                        Text("\(missing.count - 4) more missing intervals")
                            .noctis(.footnote, .tertiary)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
