import SwiftUI
import NoctisCore

/// The screen while a night is tracked, and the summary after it. It covers the whole app: a dark room shouldn't have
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
        .animation(Pace.page, value: sleep.state)
        .background(Color.black.ignoresSafeArea())
    }
}

// MARK: - The night

/// The device's own night sky with its two eyes, the time, when you will be woken, and a glass ring to hold. After a little
/// while all of it dims, so it doesn't light the room; a touch brings it back.
private struct NightView: View {
    @Environment(SleepSession.self) private var sleep
    @Environment(\.noctisNow) private var adjustNow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var awake = true
    @State private var fade: Task<Void, Never>?
    @State private var eyes = EyesController(mood: .rest, seed: 7)

    var body: some View {
        ZStack {
            TimelineView(.everyMinute) { timeline in
                NightHorizon(dawn: dawn(at: adjustNow(timeline.date))).ignoresSafeArea()
            }
            .opacity(awake ? 1 : 0.22)
            .animation(awake ? Pace.page : Pace.sunrise, value: awake)
            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 56)
                    EyesView(controller: eyes, bloom: 1, color: Quiet.eye)
                        .frame(maxWidth: 320)
                        .aspectRatio(320 / 150, contentMode: .fit)
                        .padding(.horizontal, 24)
                    clock.padding(.top, 30)
                    wakeLine.padding(.top, 18)
                    Spacer(minLength: 40)
                    if let error = sleep.syncError {
                        Text(error).font(.subheadline).foregroundStyle(Quiet.nightInk).multilineTextAlignment(.center).padding(.bottom, 8)
                        Button("Leave without report") { sleep.leaveReport() }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Quiet.nightInk)
                            .frame(minHeight: 44)
                            .padding(.bottom, 12)
                    }
                    if sleep.syncing {
                        ProgressView("Bringing your night home").tint(Quiet.nightInk).foregroundStyle(Quiet.nightInk)
                            .padding(.bottom, 24)
                    } else {
                        HoldRing(title: "Hold to end the night", done: "I’m up") { sleep.wakeUp() }
                            .padding(.bottom, 20)
                    }
                }
                .frame(maxWidth: .infinity)
                .containerRelativeFrame(.vertical, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            .opacity(awake ? 1 : 0.2)
            .animation(awake ? Pace.page : Pace.sunrise, value: awake)
        }
        .environment(\.colorScheme, .dark)
        .contentShape(Rectangle())
        .onTapGesture { wake() }
        .onAppear { wake() }
        .onDisappear { fade?.cancel() }
        .statusBarHidden(!awake)
        .persistentSystemOverlays(.hidden)
    }

    /// How far the night has gone toward the alarm, 0 to 1: the light along the horizon follows it.
    private func dawn(at now: Date) -> Double {
        guard let start = sleep.started, let alarm = sleep.nextAlarm?.at, alarm > start else { return 0.35 }
        return min(max(now.timeIntervalSince(start) / alarm.timeIntervalSince(start), 0), 1)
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

    private var elapsedLabel: String {
        let elapsed = sleep.elapsed(at: adjustNow(Date()))
        return elapsed >= SleepSession.longest ? "NOCTIS. 16 hours reached. Collect the report." : "NOCTIS, tracking your night for \(sleepDuration(elapsed))."
    }

    private var clock: some View {
        TimelineView(.everyMinute) { timeline in
            let now = adjustNow(timeline.date)
            QuietNumber(QuietTime.parts(now).hm, size: 104, weight: .thin, color: Quiet.nightInk)
                .contentTransition(.numericText())
                .frame(maxWidth: .infinity)
                .animation(reduceMotion ? nil : .smooth, value: now)
                .accessibilityLabel(now.formatted(date: .complete, time: .shortened) + ". " + elapsedLabel)
        }
    }

    @ViewBuilder private var wakeLine: some View {
        if let next = sleep.nextAlarm {
            HStack(spacing: 8) {
                Image(systemName: "sunrise.fill").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color(hex: 0xFFB27A))
                Text("Wakes you \(QuietTime.short(next.at))")
                    .font(.system(.callout, weight: .medium))
                    .foregroundStyle(Quiet.nightInk)
                if next.alarm.window > 0 {
                    Text("from \(QuietTime.short(next.at.addingTimeInterval(-Double(next.alarm.window) * 60)))")
                        .font(.callout)
                        .foregroundStyle(Quiet.nightMuted)
                }
            }
            .padding(.horizontal, 20)
            .frame(minHeight: 44)
            .glassSurface(Capsule())
            .accessibilityElement(children: .combine)
        } else {
            Text("Check NOCTIS for your next alarm.")
                .font(.callout)
                .foregroundStyle(Quiet.nightMuted)
                .multilineTextAlignment(.center)
        }
    }
}

/// A ring that must be held for a second, so a hand in the dark doesn't end the night. The amber fills round it as you hold.
/// VoiceOver can press it at once.
struct HoldRing: View {
    let title: String
    let done: String
    let action: () -> Void
    @State private var progress: CGFloat = 0
    @State private var finished = false

    var body: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle().strokeBorder(Quiet.nightInk.opacity(0.18), lineWidth: 2)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Color(hex: 0xFFB27A), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(1)
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Quiet.nightInk.opacity(0.9))
                    .frame(width: 20, height: 20)
                    .scaleEffect(progress > 0 ? 0.8 : 1)
                    .animation(.easeOut(duration: 0.3), value: progress > 0)
            }
            .frame(width: 80, height: 80)
            .glassSurface(Circle())
            .contentShape(Circle())
            .onLongPressGesture(minimumDuration: Pace.holdSeconds, maximumDistance: 40) {
                finished = true
                Haptics.success()
                action()
            } onPressingChanged: { pressing in
                if pressing { Haptics.tap() }
                withAnimation(pressing ? .linear(duration: Pace.holdSeconds) : Pace.state) { progress = pressing ? 1 : 0 }
            }
            Text(finished ? done : title)
                .font(.footnote)
                .foregroundStyle(Quiet.nightMuted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(done)
        .accessibilityHint("Ends the night and shows how it went. NOCTIS keeps the numbers for up to 16 hours, so you can lock your phone.")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }
}

// MARK: - The morning

/// After the night: how it went in one figure and one line, and when NOCTIS wakes you next. The full report is behind a tap.
private struct MorningView: View {
    @Environment(SleepSession.self) private var sleep

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Morning")
                    .font(.system(.headline, weight: .semibold))
                    .foregroundStyle(Ink.primary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                EyeMark()
            }
            .padding(.horizontal, Quiet.margin)
            .frame(minHeight: 44)
            .padding(.top, 6)

            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let night = sleep.finished {
                        QuietNightSummary(night: night, label: "Last night", voice: .morning, tooShort: sleep.finishedTooShort)
                            .padding(.top, 36)
                        if !sleep.finishedTooShort {
                            QuietDisclosure("Full report") { NightReport(night: night) }.padding(.top, 22)
                        }
                    }
                    if let next = sleep.nextAlarm {
                        QuietNote(text: "Next wake  \(QuietTime.short(next.at))", dot: true).padding(.top, 28)
                    }
                }
                .padding(.horizontal, Quiet.margin)
                .padding(.bottom, 24)
            }
            .scrollIndicators(.hidden)

            QuietButton(title: "Done") { sleep.closeMorning() }
                .padding(.horizontal, Quiet.margin)
                .padding(.top, 8)
                .padding(.bottom, 16)
        }
        .background(Ink.page.ignoresSafeArea())
    }
}
