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

/// Almost black. Softly lit eyes, the time, the alarm, and a ring to hold. After a little while it dims to almost nothing, so it
/// doesn't light the room; a touch brings it back.
private struct NightView: View {
    @Environment(SleepSession.self) private var sleep
    @Environment(\.noctisNow) private var adjustNow
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var awake = true
    @State private var fade: Task<Void, Never>?
    @State private var eyes = EyesController(mood: .sleep, seed: 7)

    var body: some View {
        ZStack {
            Quiet.night.ignoresSafeArea()
            // A breath of amber behind the eyes and of blue at the top, the only colour in the room.
            RadialGradient(colors: [Quiet.amberNight.opacity(0.10), .clear], center: UnitPoint(x: 0.5, y: 0.34),
                           startRadius: 0, endRadius: 320)
                .ignoresSafeArea()
            RadialGradient(colors: [Color(hex: 0x6F8CFF).opacity(0.10), .clear], center: .top, startRadius: 0, endRadius: 300)
                .ignoresSafeArea()
            ScrollView {
                VStack(spacing: 0) {
                    Text("NOCTIS")
                        .font(.custom("Manrope-ExtraBold", size: 12, relativeTo: .caption))
                        .tracking(4)
                        .foregroundStyle(Quiet.nightDim)
                        .padding(.top, 24)
                        .accessibilityLabel(elapsedLabel)
                    Spacer(minLength: 32)
                    EyesView(controller: eyes, bloom: 0.9, color: Quiet.nightInk)
                        .frame(maxWidth: 300)
                        .aspectRatio(300 / 130, contentMode: .fit)
                        .padding(.horizontal, 24)
                    clock.padding(.top, 36)
                    wakeLine.padding(.top, 12)
                    Spacer(minLength: 32)
                    if let error = sleep.syncError {
                        Text(error).font(.subheadline).foregroundStyle(Quiet.nightInk).multilineTextAlignment(.center).padding(.bottom, 8)
                        Button("Leave without report") { sleep.leaveReport() }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Quiet.amberNight)
                            .frame(minHeight: 44)
                        Text("NOCTIS stops automatically after 16 hours.").font(.footnote).foregroundStyle(Quiet.nightMuted).padding(.bottom, 12)
                    }
                    if sleep.syncing {
                        ProgressView("Bringing your night home").tint(Quiet.amberNight).foregroundStyle(Quiet.nightInk)
                    } else {
                        HoldRing(title: "Hold to end the night", done: "I’m up") { sleep.wakeUp() }
                    }
                    Text("You can lock your phone. NOCTIS keeps the numbers for up to 16 hours.")
                        .font(.footnote)
                        .foregroundStyle(Quiet.nightDim)
                        .multilineTextAlignment(.center)
                        .padding(.top, 18)
                        .padding(.horizontal, 28)
                        .padding(.bottom, 16)
                }
                .frame(maxWidth: .infinity)
                .containerRelativeFrame(.vertical, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            .opacity(awake ? 1 : 0.18)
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
            QuietNumber(QuietTime.parts(now).hm, size: 96, weight: .thin, color: Quiet.nightInk)
                .contentTransition(.numericText())
                .frame(maxWidth: .infinity)
                .animation(reduceMotion ? nil : .smooth, value: now)
                .accessibilityLabel(now.formatted(date: .complete, time: .shortened))
        }
    }

    @ViewBuilder private var wakeLine: some View {
        if let next = sleep.nextAlarm {
            VStack(spacing: 4) {
                Text("Alarm \(QuietTime.short(next.at))").font(.callout).foregroundStyle(Quiet.nightMuted)
                if next.alarm.window > 0 {
                    Text("May wake you from \(QuietTime.short(next.at.addingTimeInterval(-Double(next.alarm.window) * 60)))")
                        .font(.footnote).foregroundStyle(Quiet.nightDim)
                }
            }
            .multilineTextAlignment(.center)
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
        VStack(spacing: 16) {
            ZStack {
                Circle().strokeBorder(Quiet.nightInk.opacity(0.22), lineWidth: 2)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(Quiet.amberNight, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(2)
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Quiet.nightInk.opacity(0.85))
                    .frame(width: 22, height: 22)
                    .scaleEffect(progress > 0 ? 0.8 : 1)
                    .animation(.easeOut(duration: 0.3), value: progress > 0)
            }
            .frame(width: 88, height: 88)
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
                .font(.subheadline)
                .foregroundStyle(Quiet.nightMuted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(done)
        .accessibilityHint("Ends the night and shows how it went")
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
                HStack(spacing: 5) {
                    Egg().fill(Ink.primary).frame(width: 10, height: 12)
                    Egg().fill(Ink.primary).frame(width: 10, height: 12)
                }
                .accessibilityHidden(true)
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
