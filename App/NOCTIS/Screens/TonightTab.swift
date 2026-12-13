import SwiftUI
import NoctisCore

/// The evening at a glance: how NOCTIS is, what tomorrow morning looks like, and what's left to set up.
struct TonightTab: View {
    @Environment(AppModel.self) private var model
    @Environment(SleepSession.self) private var sleep
    @Environment(\.noctisNow) private var adjustNow
    @Environment(\.noctisActions) private var actions
    @Environment(\.openURL) private var openURL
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
                if let problem = sleep.problem {
                    VStack(alignment: .leading, spacing: 10) {
                        Notice(text: problem == .microphoneOff
                               ? "The microphone is off for NOCTIS. Turn it on in Settings to track a night."
                               : "The microphone is busy, maybe with a call. Try again in a moment.", kind: .error)
                        if problem == .microphoneOff, let url = URL(string: UIApplication.openSettingsURLString) {
                            SmallPill(title: "Open Settings") { openURL(url) }
                        }
                    }
                }
                PillButton(title: "Start sleep", icon: .glyph(.moon), busy: starting) {
                    starting = true
                    Task {
                        await sleep.start()
                        starting = false
                    }
                }
                Text("The phone listens to the room while you sleep. Nothing is recorded.")
                    .noctis(.footnote, .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var alarmTitle: String {
        if let next = sleep.nextAlarm {
            let at = next.at.formatted(date: .omitted, time: .shortened)
            return next.alarm.window > 0 ? "NOCTIS wakes you by \(at)" : "NOCTIS rings at \(at)"
        }
        if !model.linked { return "Track tonight’s sleep" }
        if model.alarms == nil { return "Alarms are set on NOCTIS" }
        return "No alarm on NOCTIS"
    }

    private var alarmDetail: String {
        if let next = sleep.nextAlarm {
            guard next.alarm.window > 0 else { return "Add a wake window to the alarm and NOCTIS can wake you at a light moment." }
            let from = next.at.addingTimeInterval(-Double(next.alarm.window) * 60).formatted(date: .omitted, time: .shortened)
            return "At a light moment after \(from), if you start sleep before bed."
        }
        if !model.linked { return "Link NOCTIS and it can wake you at a light moment, too." }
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
        if calendar?.linked != true {
            Button { actions.tab(.connections) } label: {
                MorningRow(glyph: .calendar, title: "Your first plan", detail: "Connect Google Calendar and NOCTIS tells you what’s first.")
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
