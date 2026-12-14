import ActivityKit
import SwiftUI
import WidgetKit

@main
struct NoctisWidgets: WidgetBundle {
    var body: some Widget {
        AlarmWidget()
        SleepActivity()
    }
}

struct Entry: TimelineEntry {
    let date: Date
    let snapshot: BedsideSnapshot
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: Date(), snapshot: BedsideSnapshot(alarm: Date().addingTimeInterval(28800), checked: Date(), enabled: true))
    }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        completion(context.isPreview ? placeholder(in: context) : current())
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let entry = current()
        let minute = Calendar.current.dateInterval(of: .minute, for: entry.date)?.start ?? entry.date
        // StandBy needs a clock that continues between reloads. No network or board polling.
        let entries = (0...60).map { offset in
            Entry(date: minute.addingTimeInterval(Double(offset) * 60), snapshot: entry.snapshot)
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
    private func current() -> Entry {
        let data = UserDefaults(suiteName: BedsideSnapshot.group)?.data(forKey: BedsideSnapshot.key)
        return Entry(date: Date(), snapshot: .decode(data))
    }
}

struct AlarmWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NoctisAlarm", provider: Provider()) { entry in
            AlarmFace(entry: entry)
                .containerBackground(for: .widget) { Color(red: 0.06, green: 0.08, blue: 0.17) }
                .privacySensitive()
        }
        .configurationDisplayName("Next alarm")
        .description("Last alarm confirmed by NOCTIS. Open the app to refresh.")
        .supportedFamilies([.accessoryInline, .accessoryRectangular, .systemSmall, .systemMedium])
    }
}

struct AlarmFace: View {
    let entry: Entry
    @Environment(\.widgetFamily) private var family
    @Environment(\.showsWidgetContainerBackground) private var background
    @Environment(\.widgetRenderingMode) private var rendering
    var body: some View {
        let snapshot = entry.snapshot
        let label = snapshot.alarmLabel(at: entry.date)
        if family == .accessoryInline {
            Label((snapshot.offline ? "Offline · " : "") + label, systemImage: "alarm")
        } else {
            VStack(alignment: .leading, spacing: 4) {
                if family == .systemSmall || family == .systemMedium {
                    if !background {
                        Text(entry.date, style: .time).font(.largeTitle.monospacedDigit())
                    } else {
                        let hour = Calendar.current.component(.hour, from: entry.date)
                        let resting = snapshot.started != nil || hour >= 21 || hour < 6
                        HStack(spacing: 8) {
                            ForEach(0..<2, id: \.self) { _ in
                                Capsule().frame(width: 14, height: snapshot.offline ? 11 : resting ? 5 : 24)
                                    .offset(x: Calendar.current.component(.minute, from: entry.date) % 2 == 0 ? 2 : -2)
                                    .animation(.easeInOut, value: entry.date)
                            }
                            Spacer()
                            Image(systemName: snapshot.started == nil ? "alarm" : "moon.fill").foregroundStyle(.orange)
                        }.accessibilityHidden(true)
                    }
                    Spacer()
                }
                Text(snapshot.offline ? "Offline · last alarm" : "Next alarm").font(.caption)
                Text(label).font(.headline.monospacedDigit()).minimumScaleFactor(0.75)
                    .contentTransition(.numericText())
                if family == .systemMedium, let alarm = snapshot.alarm, alarm > entry.date {
                    Text("In \(alarm, style: .relative)").font(.caption.monospacedDigit())
                }
                if let checked = snapshot.checked {
                    Text("Checked \(checked, style: .relative) ago").font(.caption2).lineLimit(1)
                }
            }
            .foregroundStyle(background && rendering == .fullColor ? Color.white : Color.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct SleepActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: NightActivity.self) { context in
            HStack {
                Image(systemName: "moon.stars.fill").foregroundStyle(.orange)
                VStack(alignment: .leading) {
                    Text("Tracking on NOCTIS").font(.headline)
                    Text(context.attributes.started, style: .timer).monospacedDigit()
                }
                if let alarm = context.state.alarm {
                    Label { Text(alarm, style: .time) } icon: { Image(systemName: "alarm") }
                }
            }.padding().privacySensitive()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Label("Tracking", systemImage: "moon") }
                DynamicIslandExpandedRegion(.trailing) {
                    if let alarm = context.state.alarm { Text(alarm, style: .time) }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(context.attributes.started, style: .timer).monospacedDigit()
                }
            } compactLeading: {
                Image(systemName: "moon.fill").foregroundStyle(.orange)
            } compactTrailing: {
                Text(context.attributes.started, style: .timer).monospacedDigit().frame(width: 62)
            } minimal: {
                Image(systemName: "moon.fill")
            }
        }
    }
}
