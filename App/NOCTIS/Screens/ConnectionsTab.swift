import SwiftUI
import NoctisCore

/// Google Calendar and Gmail through NOCTIS, the people it may email, and the place for tomorrow's forecast.
struct ConnectionsTab: View {
    @Environment(AppModel.self) private var model
    @Environment(\.noctisActions) private var actions

    var body: some View {
        TabPage {
            PageTitle(before: "Connected to", sun: "what matters.",
                      detail: "Say “move my dentist to Friday” or “tell Maya I’m late”. NOCTIS uses these to do it. Disconnect any time.")
            if model.linked {
                if model.reach == .offline {
                    Notice(text: "\(model.reachNote ?? "NOCTIS isn’t answering right now.") Connecting waits until it’s back.")
                }
                LabeledSection("Calendar") { calendar }
                LabeledSection("Email") { email }
            } else {
                unlinked
            }
            LabeledSection("Weather") { weather }
        }
    }

    // MARK: Not linked

    private var unlinked: some View {
        Tile {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top, spacing: 14) {
                    Glyph(name: .link, size: 22, color: Ink.dawn)
                        .frame(width: 44, height: 44)
                        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Ink.control))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Link your NOCTIS first").noctis(.headline).fixedSize(horizontal: false, vertical: true)
                        Text("Calendar and email connect to NOCTIS, not to this phone.")
                            .noctis(.small, .muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                PillButton(title: "Link NOCTIS", kind: .secondary) { actions.tab(.device) }
            }
        }
    }

    // MARK: Calendar

    private var calendar: some View {
        VStack(spacing: 12) {
            AccountCard(toolkit: .calendar,
                        why: "NOCTIS tells you what’s first in the morning, and adds or moves plans when you ask. It reads titles and times.",
                        glyph: .calendar) {
                EventList()
            }
            Tile(padding: 0) {
                RowItem(glyph: .calendar, title: "Apple Calendar") {
                    Text("Planned")
                        .noctis(.small, .muted)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 28)
                        .background(Capsule().fill(Ink.control))
                }
            }
            .accessibilityElement(children: .combine)
        }
    }

    // MARK: Email

    private var email: some View {
        AccountCard(toolkit: .gmail,
                    why: "So NOCTIS can send a short note for you, only to the people below. It reads each note back and asks before it sends. It doesn’t read your inbox.",
                    glyph: .mail) {
            VStack(alignment: .leading, spacing: 14) {
                peopleRow
                if let notes = model.remote?.notes, !notes.isEmpty, model.remote?.gmail.linked == true {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Recent notes").noctis(.label, .muted)
                        ForEach(Array(notes.prefix(5).enumerated()), id: \.offset) { _, note in
                            NoteRow(note: note)
                        }
                    }
                }
            }
        }
    }

    private var peopleRow: some View {
        Button(action: actions.people) {
            HStack(spacing: 14) {
                Glyph(name: .people, size: 21, color: Ink.dawn)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Ink.control))
                VStack(alignment: .leading, spacing: 2) {
                    Text("People NOCTIS can email").noctis(.label).fixedSize(horizontal: false, vertical: true)
                    Text(peopleLine).noctis(.small, .muted).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Chevron()
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
            .frame(minHeight: 56)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Ink.control.opacity(0.7)))
            .contentShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(PressStyle(scale: 0.985))
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the list")
    }

    private var peopleLine: String {
        let names = model.local.contacts.map(\.name)
        let list: String
        switch names.count {
        case 0: return "Nobody yet. Add the people you message most."
        case 1...3: list = names.joined(separator: ", ")
        default: list = names.prefix(2).joined(separator: ", ") + " and \(names.count - 2) more"
        }
        return model.local.contactsPending ? list + ". Waiting to reach NOCTIS." : list
    }

    // MARK: Weather

    private var weather: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: actions.place) {
                Tile(padding: 0) {
                    RowItem(glyph: .sun, title: model.local.place?.name ?? "Choose a place",
                            detail: model.local.place.map { $0.detail.isEmpty ? "For tomorrow’s forecast in this app" : $0.detail }
                                ?? "For tomorrow’s forecast in this app") { Chevron() }
                }
            }
            .buttonStyle(PressStyle(scale: 0.99))
            .accessibilityElement(children: .combine)
            .accessibilityHint("Choose where the forecast is for")
            Text("Forecasts come from Open-Meteo. Only the place’s coordinates are sent. NOCTIS finds its own weather.")
                .noctis(.small, .muted)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
        }
    }
}

// MARK: - The next days on the calendar

/// What's coming up, by day, inside the Google Calendar card.
private struct EventList: View {
    @Environment(AppModel.self) private var model
    @Environment(\.noctisNow) private var adjustNow
    @ScaledMetric(relativeTo: .footnote) private var timeWidth: CGFloat = 62

    private struct Day: Identifiable {
        let key: String
        let events: [CalendarEvent]
        var id: String { key }
    }

    /// The first six events, grouped by the day they fall on, in the order they come.
    private func days(_ events: [CalendarEvent]) -> [Day] {
        var order: [String] = []
        var byDay: [String: [CalendarEvent]] = [:]
        for event in events.prefix(6) {
            if byDay[event.date] == nil { order.append(event.date) }
            byDay[event.date, default: []].append(event)
        }
        return order.map { Day(key: $0, events: byDay[$0] ?? []) }
    }

    var body: some View {
        if model.remote?.calendar.linked == true {
            VStack(alignment: .leading, spacing: 14) {
                Hairline()
                content
            }
            .animation(.easeOut(duration: 0.25), value: model.events?.count)
        }
    }

    @ViewBuilder private var content: some View {
        if let events = model.events {
            if events.isEmpty {
                Text("Nothing in the next week.").noctis(.small, .muted)
            } else {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(days(events)) { day in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(Words.dayLabel(day.key, now: adjustNow(Date()))).noctis(.eyebrow, .dawn)
                            ForEach(day.events) { event in
                                HStack(alignment: .firstTextBaseline, spacing: 12) {
                                    Text(event.time).noctis(.small, .muted, tabular: true)
                                        .frame(width: timeWidth, alignment: .leading)
                                    Text(event.title).noctis(.label).fixedSize(horizontal: false, vertical: true)
                                    Spacer(minLength: 0)
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                }
            }
        } else if model.reach == .offline {
            Text("Can’t reach NOCTIS right now.").noctis(.small, .muted)
        } else {
            HStack(spacing: 12) {
                EyesLoader(width: 40, color: Ink.muted)
                Text("Looking at your calendar").noctis(.small, .muted)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

/// One note NOCTIS sent: who it went to, what it was about, and when.
private struct NoteRow: View {
    let note: Note

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text("To \(note.to): \(note.subject)")
                .noctis(.small)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 4)
            Text(note.at).noctis(.small, .muted, tabular: true)
        }
        .accessibilityElement(children: .combine)
    }
}
