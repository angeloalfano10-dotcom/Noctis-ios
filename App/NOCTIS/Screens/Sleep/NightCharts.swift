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
            let d = s == .awake ? max(0, night.inBed - night.asleep) : night.duration(of: s)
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
