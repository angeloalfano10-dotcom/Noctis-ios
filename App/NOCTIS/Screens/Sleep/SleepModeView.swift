import SwiftUI
import NoctisCore

/// The screen while a night is tracked, and the morning summary after it. It covers the whole app: a dark room shouldn't have
/// a bright tab bar in it.
struct SleepModeView: View {
    @Environment(SleepSession.self) private var sleep

    var body: some View {
        ZStack {
            switch sleep.state {
            case .morning: MorningView().transition(.opacity)
            default: NightView().transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.6), value: sleep.state)
        .background(Color.black.ignoresSafeArea())
    }
}

// MARK: - The night

private struct NightView: View {
    @Environment(SleepSession.self) private var sleep
    @Environment(\.noctisNow) private var adjustNow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The screen fades to almost nothing after a little while, so it doesn't light the room. A touch brings it back.
    @State private var awake = true
    @State private var fade: Task<Void, Never>?

    var body: some View {
        ZStack {
            // The sky and its dimming reach every edge, under the clock and the home bar too.
            NightSky(strength: 1.2).ignoresSafeArea()
            Color.black.opacity(0.35).ignoresSafeArea()
            VStack(spacing: 0) {
                listeningPill.padding(.top, 12)
                Spacer(minLength: 12)
                clock
                DeviceView(mood: .sleep, bloom: 0.25)
                    .frame(width: 150)
                    .padding(.top, 28)
                RoomMeter(loudness: sleep.loudness)
                    .frame(height: 46)
                    .padding(.horizontal, 40)
                    .padding(.top, 22)
                Spacer(minLength: 12)
                wakeLine
                    .padding(.horizontal, 32)
                    .padding(.bottom, 20)
                HoldButton(title: "Hold to end the night", done: "I’m up") { sleep.wakeUp() }
                    .padding(.horizontal, 32)
                    .padding(.bottom, 12)
                Text("Leave the phone by your bed, plugged in. Face down is fine.")
                    .noctis(.footnote, .nightSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
                    .padding(.bottom, 8)
            }
            .opacity(awake ? 1 : 0.18)
            .animation(.easeInOut(duration: awake ? 0.3 : 2.5), value: awake)
        }
        .ignoresSafeArea(edges: .horizontal)
        .environment(\.colorScheme, .dark)
        .contentShape(Rectangle())
        .onTapGesture { wake() }
        .onAppear { wake() }
        .onDisappear { fade?.cancel() }
        .statusBarHidden(!awake)
        .persistentSystemOverlays(.hidden)
    }

    private func wake() {
        awake = true
        fade?.cancel()
        fade = Task {
            try? await Task.sleep(for: .seconds(10))
            guard !Task.isCancelled else { return }
            awake = false
        }
    }

    private var listeningPill: some View {
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            HStack(spacing: 8) {
                PulseDot()
                Text("Listening, \(sleepDuration(sleep.elapsed(at: timeline.date)))")
                    .noctis(.small, .night, tabular: true)
                    .contentTransition(.numericText())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Capsule().fill(Color.white.opacity(0.08)))
            .accessibilityElement(children: .combine)
        }
    }

    private var clock: some View {
        TimelineView(.everyMinute) { timeline in
            let now = adjustNow(timeline.date)
            VStack(spacing: 4) {
                Text(now.formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 84, weight: .regular, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Color.white.opacity(0.92))
                    .contentTransition(.numericText())
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text(now.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                    .noctis(.body, .nightSecondary)
            }
            .animation(reduceMotion ? nil : .smooth, value: now)
        }
    }

    @ViewBuilder private var wakeLine: some View {
        if let next = sleep.nextAlarm {
            let at = next.at.formatted(date: .omitted, time: .shortened)
            let line = next.alarm.window > 0
                ? "NOCTIS wakes you at a light moment between \(next.at.addingTimeInterval(-Double(next.alarm.window) * 60).formatted(date: .omitted, time: .shortened)) and \(at)."
                : "NOCTIS rings at \(at)."
            Label {
                Text(line).noctis(.small, .night).fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: "sunrise").foregroundStyle(Ink.lamp)
            }
            .frame(maxWidth: .infinity)
        } else {
            Text("No alarm on NOCTIS for tonight. The night is tracked all the same.")
                .noctis(.small, .nightSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A soft dot that breathes while the phone listens.
private struct PulseDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var on = false

    var body: some View {
        Circle()
            .fill(Ink.lamp)
            .frame(width: 8, height: 8)
            .background(Circle().fill(Ink.lamp.opacity(0.35)).scaleEffect(on ? 2.4 : 1).opacity(on ? 0 : 1))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: 1.8).repeatForever(autoreverses: false)) { on = true }
            }
            .accessibilityHidden(true)
    }
}

/// The room's sound as three soft lines that swell when it gets louder: a sign the phone is hearing, with nothing recorded.
private struct RoomMeter: View {
    let loudness: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let amp = CGFloat(min(1, 0.08 + loudness / 22)) * size.height / 2
                for line in 0..<3 {
                    var path = Path()
                    let phase = t * (0.8 + Double(line) * 0.35) + Double(line)
                    for x in stride(from: CGFloat(0), through: size.width, by: 2) {
                        let p = Double(x / size.width)
                        let envelope = sin(p * .pi)                // still at both ends
                        let y = size.height / 2 + CGFloat(sin(p * 9 + phase) * envelope) * amp * (1 - CGFloat(line) * 0.28)
                        if x == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
                    }
                    context.stroke(path, with: .color(Ink.lamp.opacity(0.55 - Double(line) * 0.15)), lineWidth: 1.5)
                }
            }
        }
        .accessibilityElement()
        .accessibilityLabel("The room’s sound")
        .accessibilityValue(loudness < 3 ? "Quiet" : loudness < 10 ? "Some sound" : "Loud")
    }
}

/// A button that must be held for a second, so a hand in the dark doesn't end the night. VoiceOver can press it at once.
struct HoldButton: View {
    let title: String
    let done: String
    let action: () -> Void
    @State private var progress: CGFloat = 0
    @State private var finished = false

    var body: some View {
        Text(finished ? done : title)
            .noctis(.button, .night)
            .frame(maxWidth: .infinity, minHeight: Metric.controlHeight)
            .background {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.12))
                        Capsule().fill(Ink.lamp.opacity(0.85)).frame(width: max(0, geo.size.width * progress))
                    }
                }
            }
            .clipShape(Capsule())
            .contentShape(Capsule())
            .onLongPressGesture(minimumDuration: 1.0, maximumDistance: 40) {
                finished = true
                Haptics.success()
                action()
            } onPressingChanged: { pressing in
                if pressing { Haptics.tap() }
                withAnimation(pressing ? .linear(duration: 1.0) : .easeOut(duration: 0.25)) { progress = pressing ? 1 : 0 }
            }
            .accessibilityElement()
            .accessibilityLabel(done)
            .accessibilityHint("Ends the night and shows how it went")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { action() }
    }
}

// MARK: - The morning

private struct MorningView: View {
    @Environment(SleepSession.self) private var sleep
    @Environment(AppModel.self) private var model
    @Environment(\.noctisNow) private var adjustNow
    @State private var hop = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                if let night = sleep.finished {
                    if sleep.finishedTooShort {
                        Tile {
                            Text("That was under ten minutes, so it isn’t kept. Start sleep again at bedtime.")
                                .noctis(.body)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        NightReport(night: night)
                    }
                }
                PillButton(title: "Done") { sleep.closeMorning() }
            }
            .padding(.horizontal, Metric.margin)
            .padding(.top, 12)
            .padding(.bottom, 32)
        }
        .background(Ink.page)
        .overlay(alignment: .top) {
            // The report scrolls under a bar, not under the clock: a zero-height strip that grows over the status bar.
            Rectangle().fill(.bar).frame(height: 0).ignoresSafeArea(edges: .top)
        }
        .task {
            try? await Task.sleep(for: .milliseconds(500))
            hop += 1
        }
    }

    private var header: some View {
        ZStack(alignment: .bottomLeading) {
            DawnSky()
            VStack(alignment: .leading, spacing: 12) {
                DeviceView(mood: .rest, hopSignal: hop, bloom: 0.6)
                    .frame(width: 120)
                    .frame(maxWidth: .infinity)
                Text(greeting).noctis(.hero, .night).accessibilityAddTraits(.isHeader)
            }
            .padding(20)
        }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .environment(\.colorScheme, .dark)
    }

    private var greeting: String {
        let name = model.name
        return name.isEmpty ? "Good morning." : "Good morning, \(name)."
    }
}

/// Dawn: night at the top giving way to the lamp-amber of sunrise, the light rising slowly.
private struct DawnSky: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var risen = false

    var body: some View {
        LinearGradient(colors: [Color(hex: 0x10122A), Color(hex: 0x3B2A4A), Color(hex: 0xC8794A), Color(hex: 0xFFC27A)],
                       startPoint: .top, endPoint: .bottom)
            .overlay {
                RadialGradient(colors: [Color(hex: 0xFFE2B0).opacity(0.75), .clear], center: .bottom, startRadius: 0,
                               endRadius: risen ? 260 : 90)
            }
            .onAppear {
                if reduceMotion { risen = true } else { withAnimation(.easeOut(duration: 2.4)) { risen = true } }
            }
            .accessibilityHidden(true)
    }
}
