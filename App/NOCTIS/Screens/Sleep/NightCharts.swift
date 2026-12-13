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
            AxisMarks(values: .stride(by: .hour, count: night.inBed > 6 * 3600 ? 2 : 1)) { _ in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [2, 3]))
                    .foregroundStyle(onNight ? Color.white.opacity(0.18) : Ink.separator)
                AxisValueLabel(format: .dateTime.hour(.defaultDigits(amPM: .abbreviated)).minute())
                    .foregroundStyle(onNight ? Color.white.opacity(0.6) : Ink.secondary)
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
            if reduceMotion { drawn = 1 } else { withAnimation(.easeInOut(duration: 1.1).delay(0.15)) { drawn = 1 } }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Phases of the night")
        .accessibilityValue(Self.spoken(night))
    }

    static func spoken(_ night: SleepNight) -> String {
        SleepInk.order.compactMap { s in
            let d = night.duration(of: s)
            return d >= 60 ? "\(s.longName) \(sleepDuration(d))" : nil
        }.joined(separator: ", ")
    }
}

/// How the night divided up: one bar in proportion, and the phases under it with their time.
struct PhaseBreakdown: View {
    let night: SleepNight
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var grown = false

    var body: some View {
        let total = max(1, night.inBed)
        VStack(alignment: .leading, spacing: 14) {
            GeometryReader { geo in
                HStack(spacing: 2) {
                    ForEach(SleepInk.order, id: \.self) { s in
                        let share = night.duration(of: s) / total
                        if share > 0.004 {
                            Rectangle()
                                .fill(SleepInk.color(s).gradient)
                                .frame(width: max(2, (geo.size.width - 6) * share * (grown ? 1 : 0)))
                        }
                    }
                    Spacer(minLength: 0)
                }
                .clipShape(Capsule())
            }
            .frame(height: 12)
            VStack(spacing: 10) {
                ForEach(SleepInk.order, id: \.self) { s in
                    let d = night.duration(of: s)
                    HStack(spacing: 10) {
                        Circle().fill(SleepInk.color(s)).frame(width: 10, height: 10)
                        Text(s.longName).noctis(.label)
                        Spacer(minLength: 8)
                        Text(sleepDuration(d)).noctis(.label, .primary, tabular: true).contentTransition(.numericText())
                        Text("\(Int((d / total * 100).rounded()))%")
                            .noctis(.small, .secondary, tabular: true)
                            .frame(minWidth: 40, alignment: .trailing)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .onAppear {
            if reduceMotion { grown = true } else { withAnimation(.spring(response: 0.9, dampingFraction: 0.85).delay(0.2)) { grown = true } }
        }
    }
}

/// Seven nights side by side, each bar split into its phases, with the week's average as a line.
struct WeekChart: View {
    let week: [(day: Date, night: SleepNight?)]

    private struct Slice: Identifiable {
        let id: String
        let day: Date
        let stage: SleepStage
        let hours: Double
    }

    private var slices: [Slice] {
        week.flatMap { entry -> [Slice] in
            guard let n = entry.night else { return [] }
            return SleepInk.order.reversed().filter { $0 != .awake }.map { s in
                Slice(id: "\(entry.day.timeIntervalSince1970)-\(s.rawValue)", day: entry.day, stage: s, hours: n.duration(of: s) / 3600)
            }
        }
    }

    private var average: Double? {
        SleepTrend.averageAsleep(week.compactMap(\.night)).map { $0 / 3600 }
    }

    var body: some View {
        Chart {
            ForEach(slices) { slice in
                BarMark(x: .value("Night", slice.day, unit: .day), y: .value("Hours", slice.hours), width: .ratio(0.55))
                    .foregroundStyle(SleepInk.color(slice.stage))
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            if let average {
                RuleMark(y: .value("Average", average))
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    .foregroundStyle(Ink.secondary)
                    .annotation(position: .top, alignment: .trailing) {
                        Text("Average " + sleepDuration(average * 3600)).font(.caption2.weight(.semibold)).foregroundStyle(Ink.secondary)
                    }
            }
        }
        .chartXScale(domain: (week.first?.day ?? Date())...(Calendar.current.date(byAdding: .day, value: 1, to: week.last?.day ?? Date()) ?? Date()))
        .chartXAxis {
            AxisMarks(values: .stride(by: .day)) { _ in
                AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true).foregroundStyle(Ink.secondary)
            }
        }
        .chartYAxis {
            AxisMarks(position: .trailing, values: [0, 4, 8]) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5)).foregroundStyle(Ink.separator)
                AxisValueLabel { if let h = value.as(Int.self) { Text("\(h) h").foregroundStyle(Ink.secondary) } }
            }
        }
        .chartYScale(domain: 0...10)
        .chartLegend(.hidden)
        .frame(height: 170)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("The last seven nights")
        .accessibilityValue(week.compactMap { entry in
            entry.night.map { entry.day.formatted(.dateTime.weekday(.wide)) + ", " + sleepDuration($0.asleep) }
        }.joined(separator: ". "))
    }
}
