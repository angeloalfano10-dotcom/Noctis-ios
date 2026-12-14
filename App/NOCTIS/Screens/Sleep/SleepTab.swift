import SwiftUI
import NoctisCore

/// Latest estimate, trends, then individual nights by wake date.
struct SleepTab: View {
    @Environment(SleepSession.self) private var sleep
    @Environment(\.noctisNow) private var adjustNow
    @Environment(\.noctisActions) private var actions

    var body: some View {
        TabPage(title: "Sleep") {
            if let last = sleep.book.latest {
                NightReport(night: last, overview: true)
                TrendPanel(nights: sleep.book.nights, today: adjustNow(Date()))
                WatchComparison(night:last).id(last.id)
                if let letter = SleepLetter.text(sleep.book.nights,at:adjustNow(Date())) {
                    Tile {
                        DisclosureGroup {
                            Text(letter).noctis(.body).lineSpacing(4).padding(.top,12)
                        } label: { Label("Your Sunday letter",systemImage:"envelope.open") }
                    }
                }
                history
            } else {
                empty
            }
            HowItWorks()
        }
    }

    // MARK: Before the first night

    private var empty: some View {
        NightWindow {
            VStack(alignment: .leading, spacing: 16) {
                DeviceView(mood: .sleep, bloom: 0.35)
                    .frame(width: 120)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your first night shows here").noctis(.hero, .night).fixedSize(horizontal: false, vertical: true)
                    Text("Start sleep on NOCTIS tonight, and your estimate arrives here in the morning.")
                        .noctis(.body, .nightSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                PillButton(title: "Go to Tonight") { actions.tab(.tonight) }
            }
            .padding(20)
        }
    }

    // MARK: Every night

    @State private var date = Date()
    @State private var calendarOpen = false
    private var history: some View {
        LabeledSection("Night history") {
            DisclosureGroup("Browse by wake date", isExpanded: $calendarOpen) {
                DatePicker("Wake date", selection: $date, in: ...adjustNow(Date()), displayedComponents: .date)
                    .datePickerStyle(.graphical)
            }
            .onAppear { date = sleep.book.latest?.end ?? adjustNow(Date()) }
            let entries = sleep.book.nights.filter { !calendarOpen || Calendar.current.isDate($0.end, inSameDayAs: date) }
            if entries.isEmpty { Footnote("No night recorded for this date.") }
            Tile(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(entries.prefix(calendarOpen ? 90 : 7).enumerated()), id: \.element.id) { index, night in
                        if index > 0 { Hairline().padding(.leading, Metric.rowPadding) }
                        NavigationLink(value: night.id) {
                            NightRow(night: night, title: night.title(now: adjustNow(Date())))
                        }
                        .buttonStyle(RowPressStyle())
                    }
                }
            }
        }
        .navigationDestination(for: UUID.self) { id in
            if let night = sleep.book.nights.first(where: { $0.id == id }) {
                NightPage(night: night)
            }
        }
    }
}

/// A night in the list: when, how long, and a thumbnail of its phases.
private struct NightRow: View {
    let night: SleepNight
    let title: String

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).noctis(.label)
                Text(night.hasSleep ? sleepDuration(night.asleep) + " asleep" : "Too little sleep to read")
                    .noctis(.small, .secondary, tabular: true)
            }
            Spacer(minLength: 8)
            PhaseStrip(night: night).frame(width: 84, height: 22)
            Chevron()
        }
        .padding(.vertical, 12)
        .padding(.horizontal, Metric.rowPadding)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the night")
    }
}

/// The night's phases in miniature: one thin bar per phase change, higher for lighter sleep.
struct PhaseStrip: View {
    let night: SleepNight
    var onNight = false

    var body: some View {
        Canvas { context, size in
            let total = max(1, night.inBed)
            for run in night.runs {
                let x = CGFloat(run.start.timeIntervalSince(night.start) / total) * size.width
                let w = max(1, CGFloat(run.end.timeIntervalSince(run.start) / total) * size.width)
                let h = size.height * CGFloat(4 - run.stage.depth) / 4
                let rect = CGRect(x: x, y: size.height - h, width: w, height: h)
                let color = onNight ? SleepInk.night(run.stage) : SleepInk.color(run.stage)
                context.fill(Path(roundedRect: rect, cornerRadius: 1), with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}

/// One earlier night, on its own page.
struct NightPage: View {
    let night: SleepNight
    @Environment(SleepSession.self) private var sleep
    @Environment(\.noctisNow) private var adjustNow
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                NightReport(night: night)
                if !sleep.book.showsSamples {
                    PillButton(title: "Delete this night", kind: .destructive) { confirmDelete = true }
                }
            }
            .padding(.horizontal, Metric.margin)
            .padding(.top, 6)
            .padding(.bottom, 32)
        }
        .background(Ink.page)
        .navigationTitle(night.title(now: adjustNow(Date())))
        .navigationBarTitleDisplayMode(.large)
        .confirmationDialog("Delete this night?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                sleep.book.delete(night.id)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("It’s removed from this phone. NOCTIS holds the last readings until it restarts or another night begins.")
        }
    }
}

/// How the phone reads a night, in plain words. Closed at the end of the page; it opens on a tap.
private struct HowItWorks: View {
    @State private var open = false

    var body: some View {
        Tile(padding: 0) {
            DropdownRow(glyph: .info, title: "How it works", open: $open) {
                VStack(spacing: 0) {
                    RowItem(glyph: .moon, title: "NOCTIS measures room sound",
                            detail: "Quiet stretches and short bursts help estimate sleep. Other people and pets can affect the result.")
                    Hairline().padding(.leading, Metric.rowInset)
                    RowItem(glyph: .shield, title: "Nothing is recorded",
                            detail: "Every 30 seconds NOCTIS keeps a sound level and a count of bursts. Your phone gets those numbers in the morning.")
                    Hairline().padding(.leading, Metric.rowInset)
                    RowItem(glyph: .device, title: "NOCTIS wakes you gently",
                            detail: "A wake window lets NOCTIS ring early when it hears stirring.")
                    Hairline().padding(.leading, Metric.rowInset)
                    RowItem(glyph: .info, title: "Estimates, not measurements",
                            detail: "NOCTIS is not a medical device and doesn’t diagnose or treat any sleep condition.")
                }
            }
        }
    }
}
