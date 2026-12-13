import Charts
import SwiftUI
import NoctisCore

/// The night as a staircase of phases: awake at the top, deep sleep at the bottom, time along the side. It draws itself from
/// left to right the first time it appears, the way the night went.
struct Hypnogram: View {
    let night: SleepNight
    var onNight = false
    var height: CGFloat = 176

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drawn: CGFloat = 0

    private struct Run: Identifiable {
        let id: Int
        let stage: SleepStage
        let start: Date
        let end: Date
    }

    private var runs: [Run] {
        night.runs.enumerated().map { Run(id: $0.offset, stage: $0.element.stage, start: $0.element.start, end: $0.element.end) }
    }

    private func color(_ s: SleepStage) -> Color { onNight ? SleepInk.night(s) : SleepInk.color(s) }

    var body: some View {
        Chart(runs) { run in
            RectangleMark(xStart: .value("From", run.start), xEnd: .value("To", run.end),
                          y: .value("Phase", run.stage.chartName), height: .ratio(0.72))
                .foregroundStyle(color(run.stage).gradient)
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
        }
        .chartYScale(domain: SleepInk.order.map(\.chartName))
        .chartXScale(domain: night.start...max(night.end, night.start.addingTimeInterval(60)))
        .chartXAxis {
            // Faint hour lines without labels, and only two times written: when the night began and when it ended.
            AxisMarks(values: .stride(by: .hour)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
                    .foregroundStyle(onNight ? Color.white.opacity(0.18) : Ink.separator)
            }
            AxisMarks(values: [night.start, night.end]) { value in
                AxisTick(length: 4).foregroundStyle(onNight ? Color.white.opacity(0.4) : Ink.tertiary)
                AxisValueLabel(anchor: value.index == 0 ? .topLeading : .topTrailing) {
                    if let at = value.as(Date.self) {
                        Text((value.index == 0 ? "Bed " : "Up ") + at.formatted(date: .omitted, time: .shortened))
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(onNight ? Color.white.opacity(0.7) : Ink.secondary)
                    }
                }
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading) { value in
                AxisValueLabel {
                    if let name = value.as(String.self) {
                        Text(name).font(.caption2.weight(.semibold))
                            .foregroundStyle(onNight ? Color.white.opacity(0.7) : Ink.secondary)
                    }
                }
            }
        }
        .frame(height: height)
        .mask(alignment: .leading) {
            GeometryReader { geo in
                Rectangle().frame(width: geo.size.width * drawn)
            }
        }
        .onAppear {
            if reduceMotion { drawn = 1 } else { withAnimation(Pace.page.delay(0.12)) { drawn = 1 } }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Phases of the night")
        .accessibilityValue(Self.spoken(night))
    }

    /// What VoiceOver reads instead of the bars: "In bed 11:20 PM to 7:05 AM. Deep sleep 1 hour 40 minutes, light sleep
    /// 4 hours, awake 20 minutes."
    static func spoken(_ night: SleepNight) -> String {
        let span = "In bed \(night.start.formatted(date: .omitted, time: .shortened)) to \(night.end.formatted(date: .omitted, time: .shortened)). "
        let parts = [SleepStage.deep, .light, .rem, .awake].compactMap { s -> String? in
            let d = night.duration(of: s)
            return d >= 60 ? "\(s.title) \(spokenDuration(d))" : nil
        }
        return span + parts.joined(separator: ", ") + "."
    }
}

/// "1 hour 40 minutes": a duration in words, for VoiceOver, which reads "h" and "min" as letters.
func spokenDuration(_ seconds: TimeInterval) -> String {
    let total = Int((seconds / 60).rounded())
    let h = total / 60, m = total % 60
    var parts: [String] = []
    if h > 0 { parts.append(h == 1 ? "1 hour" : "\(h) hours") }
    if m > 0 || h == 0 { parts.append(m == 1 ? "1 minute" : "\(m) minutes") }
    return parts.joined(separator: " ")
}

/// Seven nights side by side: one bar a night, its day under it and its hours above it, so the best and worst nights can be
/// named from the labels alone. The average is said in words above the chart, not drawn.
struct WeekChart: View {
    let week: [(day: Date, night: SleepNight?)]

    private struct Bar: Identifiable {
        let id: Date
        let hours: Double
        let label: String
    }

    private var bars: [Bar] {
        week.map { entry in
            let hours = (entry.night?.asleep ?? 0) / 3600
            return Bar(id: entry.day, hours: hours, label: entry.night == nil ? "" : Self.short(hours))
        }
    }

    /// "7.2 h": short enough to sit over a narrow bar.
    static func short(_ hours: Double) -> String {
        String(format: "%.1f h", (hours * 10).rounded() / 10)
    }

    var body: some View {
        Chart(bars) { bar in
            BarMark(x: .value("Night", bar.id, unit: .day), y: .value("Hours asleep", bar.hours), width: .ratio(0.6))
                .foregroundStyle(SleepInk.color(.light).gradient)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .annotation(position: .top, spacing: 4) {
                    Text(bar.label).font(.caption2.weight(.semibold).monospacedDigit()).foregroundStyle(Ink.secondary)
                }
        }
        .chartXScale(domain: (week.first?.day ?? Date())...(Calendar.current.date(byAdding: .day, value: 1, to: week.last?.day ?? Date()) ?? Date()))
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) { _ in
                AxisValueLabel(format: .dateTime.weekday(.abbreviated), centered: true).foregroundStyle(Ink.secondary)
            }
        }
        .chartYAxis(.hidden)
        .chartYScale(domain: 0...11)
        .chartLegend(.hidden)
        .frame(height: 170)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Hours asleep, the last seven nights")
        .accessibilityValue(week.compactMap { entry in
            entry.night.map { entry.day.formatted(.dateTime.weekday(.wide)) + ", " + spokenDuration($0.asleep) }
        }.joined(separator: ". "))
    }
}
