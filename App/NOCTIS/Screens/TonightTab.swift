import SwiftUI
import NoctisCore

/// The evening at a glance: how NOCTIS is, what tomorrow morning looks like, and what's left to set up.
struct TonightTab: View {
    @Environment(AppModel.self) private var model
    @Environment(SleepSession.self) private var sleep
    @Environment(\.noctisNow) private var adjustNow
    @Environment(\.noctisActions) private var actions
    @State private var starting = false

    var body: some View {
        TabPage(title: "Tonight") {
            hero
            LabeledSection("Bedtime") { bedtime }
            if let last = sleep.book.latest { lastNight(last) }
            LabeledSection("Tomorrow morning") { morningCard }
            checklist
            LabeledSection("Try saying") { phrases }
        }
    }

    // MARK: Bedtime

    private var bedtime: some View {
        Tile {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: "sunrise.fill")
                        .font(.title2)
                        .foregroundStyle(Ink.accent)
                        .symbolRenderingMode(.hierarchical)
                        .frame(width: 30)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(alarmTitle).noctis(.headline).fixedSize(horizontal: false, vertical: true)
                        Text(alarmDetail).noctis(.small, .secondary).fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .accessibilityElement(children: .combine)
                if let next = sleep.nextAlarm {
                    DawnWindow(at: next.at, minutes: next.alarm.window)
                }
                if let confirmed = model.alarmsConfirmedAt, model.remote?.bedside == true {
                    Button { model.refresh(force: true) } label: {
                        HStack(spacing: 8) {
                            Image(systemName: model.reach == .offline ? "wifi.slash" : "checkmark.circle.fill")
                            TimelineView(.everyMinute) { timeline in
                                Text("Last confirmed " + Words.ago(confirmed, now: timeline.date))
                                    .noctis(.small, .secondary, tabular: true)
                            }
                            Spacer()
                            Image(systemName: "arrow.clockwise")
                        }.frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Checks the alarms on NOCTIS again")
                }
                if let error = sleep.syncError { Notice(text: error, kind: .error) }
                if sleep.canStart {
                    PillButton(title: "Start sleep on NOCTIS", icon: .glyph(.moon), busy: starting) {
                        starting = true
                        Task {
                            await sleep.start()
                            starting = false
                            if sleep.syncError == nil { Haptics.success() } else { Haptics.warning() }
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(Array(Self.steps.enumerated()), id: \.offset) { index, step in
                            Text("\(index + 1). \(step)")
                                .noctis(.footnote, .secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .accessibilityElement(children: .combine)
                } else if model.linked {
                    SmallPill(title: "Refresh NOCTIS") { model.refresh(force: true) }
                    Footnote("Swipe down on NOCTIS to start sleep offline. Come back here to sync the report.")
                } else {
                    SmallPill(title: "Link NOCTIS") { actions.tab(.device) }
                }
            }
        }
    }

    /// Starting a night without the phone, in three short steps.
    private static let steps = [
        "Tap Start sleep, or swipe down on NOCTIS.",
        "Leave your phone outside the bedroom.",
        "Open the app in the morning to sync.",
    ]

    private var alarmTitle: String {
        if let next = sleep.nextAlarm {
            let at = next.at.formatted(date: .omitted, time: .shortened)
            return next.alarm.window > 0 ? "NOCTIS wakes you by \(at)" : "NOCTIS rings at \(at)"
        }
        if !model.linked { return "Track tonight’s sleep" }
        if model.alarms == nil { return "Alarms haven’t synced" }
        return "No alarm on NOCTIS"
    }

    private var alarmDetail: String {
        if model.remote?.boardOffline == true { return Say.noAnswer }
        if let next = sleep.nextAlarm {
            guard next.alarm.window > 0 else { return "Add a wake window to the alarm and NOCTIS can wake you at a light moment." }
            let from = next.at.addingTimeInterval(-Double(next.alarm.window) * 60).formatted(date: .omitted, time: .shortened)
            return "From \(from) if NOCTIS hears you stir during a tracked night."
        }
        if !model.linked { return "Your bedside device estimates sleep. This phone shows your nights." }
        if model.alarms == nil { return "Swipe up on its face, or say “wake me at 6:30”." }
        return "Set one in the NOCTIS tab, or say “wake me at 6:30”."
    }

    private func lastNight(_ night: SleepNight) -> some View {
        LabeledSection(night.title(now: adjustNow(Date()))) {
            Button { actions.tab(.sleep) } label: {
                Tile {
                    HStack(spacing: 16) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(night.hasSleep ? sleepDuration(night.asleep) : "Too little sleep")
                                .noctis(.title, .primary, tabular: true)
                            Text(night.hasSleep ? "asleep, \(sleepDuration(night.duration(of: .deep))) of it deep" : "to read the night")
                                .noctis(.small, .secondary)
                        }
                        Spacer(minLength: 8)
                        PhaseStrip(night: night).frame(width: 96, height: 34)
                        Chevron()
                    }
                }
            }
            .buttonStyle(PressStyle(scale: 0.98))
            .accessibilityHint("Opens the Sleep tab")
        }
    }

    // MARK: The window onto the night

    /// NOCTIS in a window of night sky that follows the real time: its eyes follow a finger, and under it are the greeting
    /// and how it is.
    private var hero: some View {
        VStack(alignment: .leading, spacing: 10) {
            TimelineView(.everyMinute) { timeline in
                let now = adjustNow(timeline.date)
                NightWindow {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 8) {
                            EyeDots(color: .white, dot: 6)
                            Text(now.formatted(date: .omitted, time: .shortened)).noctis(.small, .nightSecondary, tabular: true)
                        }
                        DeviceView(mood: model.eyesAsleep ? .sleep : .rest, bloom: 0.5)
                            .frame(width: 176)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(greetingLine(at: now))
                                .noctis(.hero, .night)
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityAddTraits(.isHeader)
                            StatusLine(onNight: true)
                        }
                    }
                    .padding(20)
                }
            }
            if model.hasPendingChanges { PendingNote().padding(.horizontal, 4) }
        }
    }

    private func greetingLine(at now: Date) -> String {
        let greeting = Words.greeting(at: now)
        return model.name.isEmpty ? greeting + "." : greeting + ", " + model.name + "."
    }

    // MARK: Tomorrow

    private var morningCard: some View {
        Tile {
            VStack(alignment: .leading, spacing: 0) {
                weatherRow
                Hairline().padding(.vertical, 14).padding(.leading, 36)
                planRow
                Text("NOCTIS reads you this when you wake up.")
                    .noctis(.footnote, .secondary)
                    .padding(.top, 14)
            }
        }
    }

    @ViewBuilder private var weatherRow: some View {
        if let m = model.morning, model.weatherState == .ready {
            MorningRow(glyph: .sun, title: "\(m.tempAt7)° at 7:00 · \(m.words)", detail: Words.weatherDetail(m) + " · " + m.place)
        } else {
            switch model.weatherState {
            case .loading, .ready:
                HStack(spacing: 14) {
                    EyesLoader(width: 40, color: Ink.secondary).frame(width: 22)
                    Text("Checking the forecast").noctis(.label, .secondary)
                }
                .padding(.vertical, 4)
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

    @ViewBuilder private var planRow: some View {
        let calendar = model.remote?.calendar
        if calendar?.linked != true && !model.appleCalendarOn {
            Button { actions.tab(.connections) } label: {
                MorningRow(glyph: .calendar, title: "Your first plan", detail: "Connect Apple or Google Calendar and NOCTIS tells you what’s first.")
            }
            .buttonStyle(.plain)
        } else if let events = model.events {
            let tomorrow = Words.tomorrowKey(from: adjustNow(Date()))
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
                Text("Looking at your calendar").noctis(.label, .secondary)
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: What's left

    private struct SetupItem: Identifiable {
        let title: String
        let glyph: GlyphData.Name
        let done: Bool
        let tab: MainTab
        var id: String { title }
    }

    private var items: [SetupItem] {
        [SetupItem(title: "Link your NOCTIS", glyph: .device, done: model.linked, tab: .device),
         SetupItem(title: "Connect Google Calendar", glyph: .calendar, done: model.remote?.calendar.linked == true, tab: .connections),
         SetupItem(title: "Connect Gmail for notes", glyph: .mail, done: model.remote?.gmail.linked == true, tab: .connections),
         SetupItem(title: "Add people NOCTIS can email", glyph: .people, done: !model.local.contacts.isEmpty, tab: .connections),
         SetupItem(title: "Tell NOCTIS about you", glyph: .person, done: !model.local.ai.about.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, tab: .assistant)]
    }

    @ViewBuilder private var checklist: some View {
        let all = items
        let left = all.filter { !$0.done }
        if !left.isEmpty {
            LabeledSection("Make NOCTIS yours", trailing: "\(all.count - left.count) of \(all.count)") {
                Tile(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(left.prefix(3).enumerated()), id: \.element.id) { index, item in
                            if index > 0 { Hairline().padding(.leading, Metric.rowInset) }
                            Button { actions.tab(item.tab) } label: {
                                RowItem(glyph: item.glyph, title: item.title) { Chevron() }
                            }
                            .buttonStyle(RowPressStyle())
                        }
                    }
                }
            }
        }
    }

    // MARK: Things to say

    private var phrases: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 10) {
                ForEach(TrySaying.all.prefix(5), id: \.self) { phrase in
                    QuoteCard(text: phrase)
                        .scrollTransition(axis: .horizontal) { content, phase in
                            content.scaleEffect(phase.isIdentity ? 1 : 0.94).opacity(phase.isIdentity ? 1 : 0.65)
                        }
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.viewAligned)
        .contentMargins(.horizontal, Metric.margin, for: .scrollContent)
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Metric.margin)
    }
}

/// Show the earliest and latest possible wake time as a single accessible interval.
private struct DawnWindow: View {
    let at: Date
    let minutes: Int

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(at.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                    .noctis(.small, .secondary)
                Spacer()
                Text(minutes == 0 ? "Exact" : "\(minutes) min window").noctis(.small, .secondary)
            }
            Capsule()
                .fill(LinearGradient(colors: [Color(hex: 0x6F8CFF), Color(hex: 0x9FB1FF),
                                              Color(hex: 0xFFD2A2), Color(hex: 0xFF9D48)],
                                     startPoint: .leading, endPoint: .trailing))
                .frame(height: 5)
                .overlay(alignment: .trailing) {
                    Circle().fill(Ink.lamp).frame(width: 14, height: 14)
                        .shadow(color: Ink.lamp.opacity(0.55), radius: 5)
                }
            HStack {
                if minutes > 0 {
                    Text(at.addingTimeInterval(-Double(minutes) * 60), style: .time)
                        .noctis(.headline, .secondary, tabular: true)
                }
                Spacer()
                Text(at, style: .time).noctis(.title, .primary, tabular: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// An icon, a line, and a smaller line: one fact on the morning card.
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

/// Something to say to NOCTIS, on a card.
struct QuoteCard: View {
    let text: String

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Glyph(name: .quote, size: 18, color: Ink.accent)
            Text(text).noctis(.label).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(width: 236, alignment: .topLeading)
        .frame(minHeight: 136, alignment: .topLeading)         // grows with the text size instead of cutting the words off
        .background(Ink.card, in: RoundedRectangle(cornerRadius: Metric.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
