import Charts
import SwiftUI
import NoctisCore

struct TrendPanel: View {
    let nights: [SleepNight]
    let today: Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var days = 7
    @State private var selection: Date?

    var body: some View {
        let samples = SleepInsights.period(nights, ending: today, days: days)
        LabeledSection("Sleep trends") {
            Picker("Period", selection: $days) {
                ForEach([7, 30, 90], id: \.self) { Text("\($0) days").tag($0) }
            }.pickerStyle(.segmented).onChange(of: days) { selection = nil }
            Tile {
                VStack(alignment: .leading, spacing: 14) {
                    if let mean = SleepTrend.averageAsleep(samples) {
                        Text("Average sleep · \(samples.count) of \(days) nights").noctis(.small, .secondary)
                        Text(sleepDuration(mean)).noctis(.title, .primary, tabular: true)
                        chart(samples)
                            .animation(reduceMotion ? nil : Pace.page, value: days)
                        if let selection {
                            let night = samples.first { Calendar.current.isDate($0.end, inSameDayAs: selection) }
                            Text(selection.formatted(date: .abbreviated, time: .omitted) + " · " +
                                 (night.map { sleepDuration($0.asleep) } ?? "No estimate")).noctis(.small)
                        } else {
                            Footnote("Drag across the bars to read a night. Gaps mean no estimate.")
                        }
                        if let bed = SleepInsights.variation(samples.compactMap(\.fellAsleep)),
                           let wake = SleepInsights.variation(samples.compactMap(\.wokeUp)) {
                            Hairline()
                            Text("Average change between tracked nights").noctis(.headline)
                            LabeledContent("Sleep onset", value: "\(bed) min")
                            LabeledContent("Wake time", value: "\(wake) min")
                            Footnote("Smaller changes mean a more consistent schedule.")
                        }
                    } else {
                        Text("No sleep estimates in this period.").noctis(.body)
                    }
                }
            }
        }
    }

    private func chart(_ samples: [SleepNight]) -> some View {
        let cal = Calendar.current
        let last = cal.startOfDay(for: today)
        let first = cal.date(byAdding: .day, value: 1 - days, to: last) ?? last
        let end = cal.date(byAdding: .day, value: 1, to: last) ?? today
        return Chart {
            ForEach(samples) { night in
                BarMark(x: .value("Wake date", night.end, unit: .day), y: .value("Hours", night.asleep / 3600))
                    .foregroundStyle(SleepInk.light)
                    .cornerRadius(3)
                    .accessibilityLabel(night.end.formatted(date: .abbreviated, time: .omitted))
                    .accessibilityValue(spokenDuration(night.asleep))
            }
            if let selection {
                RuleMark(x: .value("Selected", selection)).foregroundStyle(Ink.accent)
            }
        }
        .chartXScale(domain: first...end)
        .chartXSelection(value: $selection)
        .chartYAxisLabel("Hours")
        .chartXAxis { AxisMarks(values: .automatic(desiredCount: 4)) { AxisValueLabel(format: .dateTime.month(.abbreviated).day()) } }
        .frame(height: 175)
    }
}
