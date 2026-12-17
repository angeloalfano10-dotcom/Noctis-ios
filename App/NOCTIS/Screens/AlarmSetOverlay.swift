import SwiftUI
import NoctisCore

/// The moment an alarm is saved on NOCTIS: the time, big, then a tick drawn round it with a haptic, so you see and feel
/// that it's set. Gone by itself after a couple of seconds, or at a tap.
@MainActor @Observable
final class AlarmCelebration {
    static let shared = AlarmCelebration()
    struct Moment: Equatable, Identifiable {
        let id = UUID()
        let alarm: DeviceAlarm
        let at: Date?
    }
    private(set) var moment: Moment?

    /// After the editor has slid away.
    func show(_ alarm: DeviceAlarm, now: Date = Date()) {
        guard alarm.on else { return }
        let at = alarm.next(after: now, calendar: alarm.resolvedCalendar())
        Task {
            try? await Task.sleep(for: .milliseconds(380))
            moment = Moment(alarm: alarm, at: at)
        }
    }

    func dismiss() { moment = nil }
}

struct AlarmSetOverlay: View {
    @State private var celebration = AlarmCelebration.shared

    var body: some View {
        ZStack {
            if let moment = celebration.moment {
                AlarmSetCard(moment: moment) { celebration.dismiss() }
                    .id(moment.id)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: celebration.moment)
    }
}

private struct AlarmSetCard: View {
    let moment: AlarmCelebration.Moment
    let close: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var numerals = false
    @State private var tick: CGFloat = 0
    @State private var ring = false
    @State private var badge = false
    @State private var words = false

    private var parts: (time: String, suffix: String?) {
        let cal = moment.alarm.resolvedCalendar()
        let date = cal.date(bySettingHour: moment.alarm.hour, minute: moment.alarm.minute, second: 0, of: Date()) ?? Date()
        let text = date.formatted(date: .omitted, time: .shortened)
        // "6:00 AM" -> "6:00" big and "AM" small; 24-hour phones show just the time.
        let bits = text.split(separator: " ", maxSplits: 1).map(String.init)
        return bits.count == 2 ? (bits[0], bits[1]) : (text, nil)
    }

    private var when: String {
        guard let at = moment.at else { return moment.alarm.daysText }
        let left = at.timeIntervalSinceNow
        let days = moment.alarm.days.isEmpty ? "" : " · \(moment.alarm.daysText)"
        return "Rings in \(sleepDuration(max(60, left)))\(days)"
    }

    /// A line with some personality, from how long there is until it rings.
    private var line: String {
        guard let at = moment.at else { return "Locked in on NOCTIS." }
        let left = at.timeIntervalSinceNow
        switch left {
        case ..<(4 * 3600): return "Power nap or early start? Either way, NOCTIS has you."
        case ..<(6.5 * 3600): return "That’s a short night. Lights out soon?"
        case ..<(9 * 3600): return "Locked in. Head to bed soon and you’ll wake up human."
        default: return "Locked in. Plenty of time for a proper night."
        }
    }

    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial).ignoresSafeArea()
            Color.black.opacity(0.45).ignoresSafeArea()
            VStack(spacing: 22) {
                ZStack {
                    Circle()
                        .stroke(Brand.dawn.opacity(0.18), lineWidth: 2)
                        .frame(width: 92, height: 92)
                        .scaleEffect(ring ? 1.5 : 1)
                        .opacity(ring ? 0 : 1)
                    Circle()
                        .fill(Brand.dawn)
                        .frame(width: 76, height: 76)
                        .scaleEffect(badge ? 1 : 0.2)
                        .opacity(badge ? 1 : 0)
                    TickShape()
                        .trim(from: 0, to: tick)
                        .stroke(Brand.ink, style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
                        .frame(width: 34, height: 26)
                }
                .frame(height: 110)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(parts.time)
                        .font(.sora(96, .thin, relativeTo: .largeTitle))
                        .monospacedDigit()
                    if let suffix = parts.suffix {
                        Text(suffix).font(.sora(28, .light, relativeTo: .title))
                    }
                }
                .foregroundStyle(.white)
                .lineLimit(1).minimumScaleFactor(0.5)
                .scaleEffect(numerals ? 1 : 0.86)
                .opacity(numerals ? 1 : 0)
                .blur(radius: numerals ? 0 : 6)
                VStack(spacing: 8) {
                    Text("Alarm set").font(.title3.weight(.semibold)).foregroundStyle(Brand.dawn)
                    Text(when).noctis(.body, .night, tabular: true)
                    Text(line).noctis(.small, .custom(Color.white.opacity(0.8)))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .opacity(words ? 1 : 0)
                .offset(y: words ? 0 : 10)
            }
            .padding(.horizontal, 36)
        }
        .contentShape(Rectangle())
        .onTapGesture { close() }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Alarm set for \(parts.time) \(parts.suffix ?? ""). \(when).")
        .accessibilityAddTraits(.isModal)
        .task {
            if reduceMotion {
                numerals = true; badge = true; tick = 1; words = true
                Haptics.success()
            } else {
                Haptics.tap()
                withAnimation(.spring(duration: 0.55, bounce: 0.3)) { numerals = true }
                try? await Task.sleep(for: .milliseconds(320))
                withAnimation(.spring(duration: 0.45, bounce: 0.45)) { badge = true }
                withAnimation(.easeOut(duration: 0.32).delay(0.1)) { tick = 1 }
                try? await Task.sleep(for: .milliseconds(300))
                Haptics.success()
                withAnimation(.easeOut(duration: 0.8)) { ring = true }
                withAnimation(.spring(duration: 0.5, bounce: 0.2)) { words = true }
            }
            try? await Task.sleep(for: .seconds(2.4))
            close()
        }
    }
}

/// A tick, drawn from its short arm to the end of the long one.
private struct TickShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY + r.height * 0.05))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.36, y: r.maxY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        return p
    }
}
