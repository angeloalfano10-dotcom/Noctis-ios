import SwiftUI
import NoctisCore

/// Tonight, in the quiet style. In the evening: the time NOCTIS wakes you, very large, with the window it may wake you early in,
/// one line about tomorrow and when to be in bed, and one button. In the morning, after a night: how it went, and the next wake.
/// Everything else (the forecast, the calendar, the goal for time in bed) waits behind one line.
struct TonightTab: View {
    @Environment(AppModel.self) private var model
    @Environment(SleepSession.self) private var sleep
    @Environment(\.noctisNow) private var adjustNow
    @Environment(\.noctisActions) private var actions
    @State private var starting = false
    @State private var eyes = EyesController(mood: .rest, seed: 11)
    /// How long people want to be in bed, in minutes. Remembered on this phone.
    @AppStorage("noctis.timeInBedGoalMinutes") private var goalMinutes = 480

    var body: some View {
        let now = adjustNow(Date())
        let presentation = TonightPresentation.build(
            now: now,
            linked: model.linked,
            reach: model.reach,
            boardOffline: model.remote?.boardOffline == true,
            bedside: model.remote?.bedside == true,
            isTracking: sleep.isTracking || model.remote?.tracking == true,
            trackingStarted: sleep.started ?? model.remote?.night,
            nextAlarm: sleep.nextAlarm,
            alarmsLoaded: model.alarms != nil,
            confirmedAt: model.alarmsConfirmedAt,
            hasPendingChanges: model.hasPendingChanges,
            latestNight: sleep.book.latest
        )
        let lastNight = morningNight(now: now, presentation: presentation)

        QuietScreen(title: "Tonight") {
            if let lastNight {
                morning(night: lastNight, now: now, presentation: presentation)
            } else {
                evening(now: now, presentation: presentation)
            }
        } footer: {
            if lastNight == nil {
                primaryActionButton(for: presentation)
                    .padding(.horizontal, Quiet.margin)
                    .padding(.top, 8)
                    .padding(.bottom, 10)
                    .background(Ink.page)
            }
        }
    }

    /// The night to show in the morning: the latest one, if it ended in the last twelve hours and it is morning.
    private func morningNight(now: Date, presentation: TonightPresentation) -> SleepNight? {
        guard presentation.kind == .morning, let night = sleep.book.latest else { return nil }
        guard now.timeIntervalSince(night.end) < 12 * 3600 || sleep.book.showsSamples else { return nil }
        return night
    }

    // MARK: Evening

    @ViewBuilder
    private func evening(now: Date, presentation: TonightPresentation) -> some View {
        Spacer(minLength: 8).frame(maxHeight: 12)
        if let next = sleep.nextAlarm {
            wakeBlock(at: next.at, window: next.alarm.window, alarm: next.alarm, presentation: presentation)
            Spacer(minLength: 24).frame(maxHeight: 40)
            planSentence(ring: next.at, now: now)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                QuietLabel("Wake")
                Text(noAlarmHeadline(for: presentation.kind))
                    .font(.system(size: 40, weight: .light))
                    .tracking(-1.4)
                    .foregroundStyle(Ink.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(presentation.statusSummary)
                    .font(.body)
                    .foregroundStyle(Ink.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(presentation.accessibilityOverview)
        }
        notes(presentation: presentation).padding(.top, 20)
        Spacer(minLength: 20)
        details(now: now)
    }

    /// The hero: a window onto the same sky NOCTIS has on its own screen, with its two eyes, the wake time very large, and the
    /// stretch in which it may wake you early. The light along the bottom edge is the sunrise you are waiting for.
    private func wakeBlock(at: Date, window: Int, alarm: DeviceAlarm, presentation: TonightPresentation) -> some View {
        let parts = QuietTime.parts(at)
        let opens = at.addingTimeInterval(-Double(window) * 60)
        let shape = RoundedRectangle(cornerRadius: 40, style: .continuous)
        return VStack(spacing: 0) {
            HStack(alignment: .center) {
                Text("WAKE")
                    .font(.system(.caption, weight: .semibold))
                    .tracking(1.6)
                    .foregroundStyle(Quiet.nightMuted)
                    .accessibilityHidden(true)
                Spacer()
                if presentation.canEditAlarm {
                    Button { actions.editAlarm(alarm) } label: {
                        Text("Change")
                            .font(.system(.subheadline, weight: .semibold))
                            .foregroundStyle(Quiet.nightInk)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 44)
                            .glassSurface(Capsule(), interactive: true)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(PressStyle(scale: 0.95))
                    .accessibilityLabel("Change wake time")
                }
            }
            .padding(.top, 14)

            EyesView(controller: eyes, bloom: 0.9, color: Quiet.eye)
                .frame(width: 150, height: 70)
                .padding(.top, 6)

            Button {
                if presentation.canEditAlarm { actions.editAlarm(alarm) }
            } label: {
                QuietNumber(parts.hm, suffix: parts.ap, size: 124, weight: .thin, color: Quiet.nightInk, suffixColor: Quiet.nightMuted)
            }
            .buttonStyle(PressStyle(scale: 0.98))
            .disabled(!presentation.canEditAlarm)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Wake time \(QuietTime.short(at)). \(presentation.nextWakeDateText ?? "")")
            .accessibilityHint(presentation.canEditAlarm ? "Tap to change." : "")
            .accessibilityAddTraits(.isButton)

            VStack(spacing: 10) {
                SunriseBar(window: window, onDark: true)
                HStack {
                    if window > 0 { Text("Window opens \(QuietTime.short(opens))") }
                    Spacer()
                    Text("Rings \(QuietTime.short(at))")
                }
                .font(.subheadline)
                .foregroundStyle(Quiet.nightMuted)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(window > 0
                    ? "The window opens at \(QuietTime.short(opens)). It rings at \(QuietTime.short(at)) at the latest."
                    : "It rings at \(QuietTime.short(at)).")
                if let date = presentation.nextWakeDateText, date != "Today" {
                    Text(date).font(.subheadline).foregroundStyle(Quiet.nightMuted).accessibilityHidden(true)
                }
            }
            .padding(.top, 12)
            .padding(.bottom, 96)
        }
        .padding(.horizontal, 22)
        .frame(maxWidth: .infinity)
        .background { NightHorizon(dawn: 0.6) }
        .clipShape(shape)
        .overlay(shape.strokeBorder(Color.white.opacity(0.10), lineWidth: 1))
        .environment(\.colorScheme, .dark)
    }

    /// "Lecture at 8:30. Bed by 11:15 PM for 8 hours."
    @ViewBuilder
    private func planSentence(ring: Date, now: Date) -> some View {
        let goal = TimeInterval(goalMinutes) * 60
        let bed = ring.addingTimeInterval(-goal)
        let first = firstPlan(ring: ring)
        QuietSentence(lead: first, rest: restOfPlan(bed: bed, ring: ring, now: now))
            .accessibilityElement(children: .combine)
    }

    private func restOfPlan(bed: Date, ring: Date, now: Date) -> Text {
        if now < bed {
            return Text("Bed by ")
                + Text(QuietTime.short(bed)).foregroundStyle(Ink.primary).underline(true, color: Quiet.amber)
                + Text(" for \(Self.hoursText(goalMinutes)).")
        }
        let left = ring.timeIntervalSince(now)
        if left > 0 { return Text("Bedtime has passed. \(sleepDuration(left)) until you wake.") }
        return Text("Sleep well.")
    }

    private static func hoursText(_ minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if m == 0 { return h == 1 ? "1 hour" : "\(h) hours" }
        return "\(h) h \(m) min"
    }

    /// The first real thing on the calendar on the day the alarm rings.
    private func firstPlan(ring: Date) -> String? {
        guard let events = model.events else { return nil }
        let before = Calendar.current.date(byAdding: .day, value: -1, to: ring) ?? ring
        let key = Words.tomorrowKey(from: before)
        guard let event = Words.firstEvent(on: key, in: events) else { return "A free morning." }
        return event.allDay ? "\(event.title), all day." : "\(event.title) at \(event.time)."
    }

    // MARK: What the device and the sync have to say

    @ViewBuilder
    private func notes(presentation: TonightPresentation) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            if let guide = presentation.deviceStartGuide { Notice(text: guide, kind: .info) }
            if let error = sleep.syncError { Notice(text: error, kind: .error) }
            if model.hasPendingChanges { PendingNote() }
            if let confirmed = presentation.lastConfirmedText {
                HStack(spacing: 6) {
                    Image(systemName: presentation.kind == .disconnected ? "wifi.slash" : "checkmark.circle")
                        .font(.footnote)
                        .foregroundStyle(Ink.secondary)
                        .accessibilityHidden(true)
                    Text(confirmed).font(.footnote).foregroundStyle(Ink.secondary).fixedSize(horizontal: false, vertical: true)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func noAlarmHeadline(for kind: TonightStateKind) -> String {
        switch kind {
        case .disconnected: return model.linked ? "NOCTIS is offline" : "Not linked yet"
        case .stale: return "Alarms not confirmed"
        default: return "No alarm set"
        }
    }

    // MARK: Morning

    @ViewBuilder
    private func morning(night: SleepNight, now: Date, presentation: TonightPresentation) -> some View {
        Spacer(minLength: 12).frame(maxHeight: 56)
        QuietNightSummary(night: night, label: "Last night", voice: .morning)
        if let error = sleep.syncError { Notice(text: error, kind: .error).padding(.top, 16) }
        Spacer(minLength: 24)
        if let next = sleep.nextAlarm {
            Button { if presentation.canEditAlarm { actions.editAlarm(next.alarm) } } label: {
                QuietNote(text: "Next wake  \(QuietTime.short(next.at))", dot: true)
                    .frame(minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(RowPressStyle())
            .accessibilityHint(presentation.canEditAlarm ? "Tap to change." : "")
        } else {
            QuietTextButton(title: "Set an alarm") { actions.editAlarm(nil) }
        }
        details(now: now).padding(.top, 8)
    }

    // MARK: Behind one line

    private func details(now: Date) -> some View {
        QuietDisclosure("Tomorrow morning") {
            VStack(alignment: .leading, spacing: 14) {
                weatherRow
                planRow(now: now)
                goalMenu
                Text("NOCTIS reads you this when you wake up.")
                    .font(.footnote)
                    .foregroundStyle(Ink.secondary)
            }
        }
    }

    private var goalMenu: some View {
        Menu {
            Picker("Time in bed", selection: $goalMinutes) {
                ForEach(Array(stride(from: 360, through: 600, by: 30)), id: \.self) { minutes in
                    Text(Self.hoursText(minutes)).tag(minutes)
                }
            }
        } label: {
            HStack(spacing: 8) {
                Text("Time in bed").foregroundStyle(Ink.primary)
                Spacer(minLength: 8)
                Text(Self.hoursText(goalMinutes)).foregroundStyle(Ink.secondary)
                Image(systemName: "chevron.up.chevron.down").font(.footnote).foregroundStyle(Ink.tertiary)
            }
            .font(.body)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Time in bed, \(Self.hoursText(goalMinutes))")
        .accessibilityHint("Choose how long you want to be in bed. Bedtime is worked out from it.")
    }

    @ViewBuilder private var weatherRow: some View {
        if let m = model.morning, model.weatherState == .ready {
            MorningRow(glyph: .sun, title: "\(m.tempAt7)° at 7:00 · \(m.words)", detail: Words.weatherDetail(m) + " · " + m.place)
        } else {
            switch model.weatherState {
            case .loading, .ready:
                HStack(spacing: 14) {
                    EyesLoader(width: 40, color: Ink.secondary).frame(width: 22)
                    Text("Checking the forecast").font(.body).foregroundStyle(Ink.secondary)
                }
            case .noPlace:
                Button(action: actions.place) {
                    MorningRow(glyph: .sun, title: "Forecast", detail: "Choose a place for the forecast.")
                }
                .buttonStyle(.plain)
            case .unavailable:
                HStack(alignment: .center, spacing: 8) {
                    MorningRow(glyph: .sun, title: "Forecast", detail: "Not available right now.")
                    SmallPill(title: "Try again") { model.refresh(force: true) }
                }
            }
        }
    }

    @ViewBuilder private func planRow(now: Date) -> some View {
        let calendar = model.remote?.calendar
        if calendar?.linked != true && !model.appleCalendarOn {
            Button { actions.tab(.connections) } label: {
                MorningRow(glyph: .calendar, title: "Your first plan", detail: "Connect Apple or Google Calendar and NOCTIS tells you what’s first.")
            }
            .buttonStyle(.plain)
        } else if let events = model.events {
            let tomorrow = Words.tomorrowKey(from: now)
            if let first = Words.firstEvent(on: tomorrow, in: events) {
                MorningRow(glyph: .calendar, title: "\(first.time) · \(first.title)", detail: "First on your calendar")
            } else {
                MorningRow(glyph: .calendar, title: "A free morning", detail: "Nothing on your calendar tomorrow.")
            }
        } else if model.reach == .offline {
            MorningRow(glyph: .calendar, title: "Your first plan", detail: "NOCTIS can’t be reached right now.")
        } else {
            HStack(spacing: 14) {
                EyesLoader(width: 40, color: Ink.secondary).frame(width: 22)
                Text("Looking at your calendar").font(.body).foregroundStyle(Ink.secondary)
            }
        }
    }

    // MARK: The one button

    @ViewBuilder
    private func primaryActionButton(for presentation: TonightPresentation) -> some View {
        VStack(spacing: 2) {
            switch presentation.primaryAction {
            case .startSleep:
                QuietButton(title: "Start sleep", busy: starting) {
                    starting = true
                    Task {
                        await sleep.start()
                        starting = false
                        if sleep.syncError == nil { Haptics.success() } else { Haptics.warning() }
                    }
                }
            case .returnToSleepMode:
                QuietButton(title: presentation.primaryAction.title) {
                    if !sleep.isTracking { sleep.receiveBoardNight(model.remote) }
                }
            case .setAlarm:
                QuietButton(title: presentation.primaryAction.title) { actions.editAlarm(nil) }
            case .refreshDevice:
                QuietButton(title: presentation.primaryAction.title, busy: model.isRefreshing) { model.refresh(force: true) }
            case .linkDevice:
                QuietButton(title: presentation.primaryAction.title) { actions.tab(.device) }
            case .reviewLastNight:
                QuietButton(title: presentation.primaryAction.title) { actions.tab(.sleep) }
            }
        }
    }
}

/// The bar under the wake time: a pale track, and at its end the stretch in which NOCTIS may wake you early, from blue to amber.
/// The wider the window, the longer the stretch.
private struct SunriseBar: View {
    let window: Int
    var onDark = false

    private var share: CGFloat { window <= 0 ? 0.04 : min(max(CGFloat(window) / 90, 0.1), 0.6) }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .trailing) {
                Capsule().fill(onDark ? Color.white.opacity(0.16) : Ink.fill)
                Capsule()
                    .fill(LinearGradient(colors: [Quiet.dawnBlue, onDark ? Color(hex: 0xFFB27A) : Quiet.amber], startPoint: .leading, endPoint: .trailing))
                    .frame(width: geo.size.width * share)
            }
        }
        .frame(height: 4)
        .accessibilityHidden(true)
    }
}

private struct MorningRow: View {
    let glyph: GlyphData.Name
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            Glyph(name: glyph, size: 22, color: Ink.accent).frame(width: 22).padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).noctis(.headline).fixedSize(horizontal: false, vertical: true)
                Text(detail).noctis(.small, .secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}
