import SwiftUI
import NoctisCore

/// The evening at a glance: how NOCTIS is, what tomorrow morning looks like, and what's left to set up.
struct TonightTab: View {
    @Environment(AppModel.self) private var model
    @Environment(\.noctisNow) private var adjustNow
    @Environment(\.noctisActions) private var actions

    var body: some View {
        TabPage {
            greeting
            deviceCard
            LabeledSection("Tomorrow morning") { morningCard }
            checklist
            LabeledSection("Try saying") { phrases }
            LabeledSection("Tonight") {
                Tile {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Leave your phone outside the bedroom.").noctis(.headline).fixedSize(horizontal: false, vertical: true)
                        Text("NOCTIS has your alarm and tomorrow’s plan. Set the alarm on its face, or say “wake me at 6:30”.")
                            .noctis(.body, .muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    // MARK: Greeting

    private var greeting: some View {
        TimelineView(.everyMinute) { timeline in
            let now = adjustNow(timeline.date)
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    EyeDots(dot: 7)
                    Text(Words.nowLine(at: now)).noctis(.label, .muted, tabular: true)
                }
                if model.name.isEmpty {
                    SunHeadline(before: "", sun: Words.greeting(at: now) + ".")
                } else {
                    SunHeadline(before: Words.greeting(at: now) + ",", sun: model.name + ".")
                }
            }
        }
    }

    // MARK: NOCTIS

    private var deviceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button { actions.tab(.device) } label: {
                Tile(padding: 16) {
                    HStack(spacing: 16) {
                        DeviceView(mood: model.eyesAsleep ? .sleep : .rest, interactive: false, bloom: 0.3)
                            .frame(width: 84)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(model.boardName).noctis(.headline)
                            StatusLine()
                        }
                        Spacer(minLength: 8)
                        Chevron()
                    }
                }
            }
            .buttonStyle(PressStyle(scale: 0.985))
            .accessibilityElement(children: .combine)
            .accessibilityHint("Opens your NOCTIS")
            if model.hasPendingChanges { PendingNote().padding(.horizontal, 4) }
        }
    }

    // MARK: Tomorrow

    private var morningCard: some View {
        Tile {
            VStack(alignment: .leading, spacing: 0) {
                weatherRow
                Hairline().padding(.vertical, 14)
                planRow
                Text("NOCTIS reads you this when you wake up.")
                    .noctis(.small, .muted)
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
                    EyesLoader(width: 40, color: Ink.muted).frame(width: 22)
                    Text("Checking the forecast").noctis(.label, .muted)
                }
                .padding(.vertical, 4)
            case .noPlace:
                Button(action: actions.place) {
                    MorningRow(glyph: .sun, title: "Forecast", detail: "Choose a place in Connections.")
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
                EyesLoader(width: 40, color: Ink.muted).frame(width: 22)
                Text("Looking at your calendar").noctis(.label, .muted)
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: What's left

    private struct SetupItem: Identifiable {
        let title: String
        let done: Bool
        let tab: MainTab
        var id: String { title }
    }

    private var items: [SetupItem] {
        [SetupItem(title: "Link your NOCTIS", done: model.linked, tab: .device),
         SetupItem(title: "Connect Google Calendar", done: model.remote?.calendar.linked == true, tab: .connections),
         SetupItem(title: "Connect Gmail for notes", done: model.remote?.gmail.linked == true, tab: .connections),
         SetupItem(title: "Add people NOCTIS can email", done: !model.local.contacts.isEmpty, tab: .connections),
         SetupItem(title: "Tell NOCTIS about you", done: !model.local.ai.about.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, tab: .assistant)]
    }

    @ViewBuilder private var checklist: some View {
        let all = items
        let left = all.filter { !$0.done }
        if !left.isEmpty {
            LabeledSection("Make NOCTIS yours", trailing: "\(all.count - left.count) of \(all.count)") {
                Tile(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(left.prefix(3).enumerated()), id: \.element.id) { index, item in
                            if index > 0 { Hairline().padding(.leading, Metric.rowPadding + 52) }
                            Button { actions.tab(item.tab) } label: {
                                RowItem(glyph: .plus, glyphTint: Ink.amber, title: item.title) { Chevron() }
                            }
                            .buttonStyle(PressStyle(scale: 0.99))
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
            Glyph(name: glyph, size: 22, color: Ink.dawn).frame(width: 22).padding(.top, 2)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).noctis(.headline).fixedSize(horizontal: false, vertical: true)
                Text(detail).noctis(.small, .muted).fixedSize(horizontal: false, vertical: true)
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
            Glyph(name: .quote, size: 18, color: Ink.dawn)
            Text(text).noctis(.label).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(18)
        .frame(width: 228, height: 132, alignment: .topLeading)
        .background(Ink.tile, in: RoundedRectangle(cornerRadius: Metric.cardRadius, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Metric.cardRadius, style: .continuous).strokeBorder(Ink.lift, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }
}
