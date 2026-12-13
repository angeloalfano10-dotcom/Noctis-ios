import SwiftUI
import NoctisCore

/// The nights the phone has tracked: last night in full, the week, and every night before it.
struct SleepTab: View {
    @Environment(SleepSession.self) private var sleep
    @Environment(\.noctisNow) private var adjustNow
    @Environment(\.noctisActions) private var actions

    var body: some View {
        TabPage(title: "Sleep") {
            if let last = sleep.book.latest {
                VStack(alignment: .leading, spacing: 10) {
                    Text(last.title(now: adjustNow(Date()))).noctis(.section).accessibilityAddTraits(.isHeader)
                    NightReport(night: last)
                }
                LabeledSection("This week", trailing: weekAverage) {
                    Tile { WeekChart(week: sleep.book.week(endingOn: adjustNow(Date()))) }
                }
                if sleep.book.nights.count > 1 { history }
            } else {
                empty
            }
            HowItWorks()
        }
    }

    private var weekAverage: String? {
        let week = sleep.book.week(endingOn: adjustNow(Date())).compactMap(\.night)
        return SleepTrend.averageAsleep(week).map { "Average " + sleepDuration($0) }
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
                    Text("At bedtime, tap Start sleep on the Tonight tab and leave your phone by the bed. In the morning you’ll see how long you slept and how the night went.")
                        .noctis(.body, .nightSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                PillButton(title: "Go to Tonight") { actions.tab(.tonight) }
            }
            .padding(20)
        }
    }

    // MARK: Every night

    private var history: some View {
        LabeledSection("Earlier nights") {
            Tile(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(sleep.book.nights.dropFirst().prefix(30).enumerated()), id: \.element.id) { index, night in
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
            Text("It’s removed from this phone. Nothing about your nights is kept anywhere else.")
        }
    }
}

/// How the phone reads a night, in plain words.
private struct HowItWorks: View {
    var body: some View {
        LabeledSection("How it works") {
            Tile(padding: 0) {
                VStack(spacing: 0) {
                    RowItem(glyph: .moon, title: "It listens to the room",
                            detail: "Turning over, snoring and talking each sound different. The quiet between them is sleep.")
                    Hairline().padding(.leading, Metric.rowInset)
                    RowItem(glyph: .shield, title: "Nothing is recorded",
                            detail: "Sound is measured on this phone and let go. Only the night’s summary is kept, here.")
                    Hairline().padding(.leading, Metric.rowInset)
                    RowItem(glyph: .device, title: "NOCTIS wakes you gently",
                            detail: "Give an alarm a wake window, and NOCTIS wakes you at a light moment inside it.")
                }
            }
        }
    }
}
