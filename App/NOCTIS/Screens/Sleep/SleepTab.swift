import SwiftUI
import NoctisCore

/// The Sleep tab, in the quiet style: one night in large numerals with its thin line, a strip of the last seven days to move
/// between them, and, behind one line, the weekly review, earlier nights, Apple Health and how it all works.
struct SleepTab: View {
    @Environment(SleepSession.self) private var sleep
    @Environment(\.noctisNow) private var adjustNow
    @Environment(\.noctisActions) private var actions
    /// Which of the seven days is open, 0 (six days ago) to 6 (today). Nothing picked yet: the latest night.
    @State private var picked: Int?
    /// The night open in its own page, over the tab.
    @State private var openNight: UUID?

    var body: some View {
        let now = adjustNow(Date())
        let review = WeeklySleepReview.build(from: sleep.book.nights, endingOn: now)
        let week = sleep.book.week(endingOn: now)
        let day = picked ?? (week.lastIndex(where: { $0.night != nil }) ?? 6)

        Group {
            QuietScreen(title: "Sleep") {
                if let last = sleep.book.latest {
                    Spacer(minLength: 12).frame(maxHeight: 40)
                    chosen(week: week, day: day, latest: last, now: now)
                    Spacer(minLength: 28)
                    DayStrip(week: week, selected: day) { index in
                        Haptics.selection()
                        withAnimation(Pace.page) { picked = index }
                    }
                    if let average = review.averageEstimatedDuration {
                        QuietNote(text: "\(QuietTime.hoursMinutes(average)) average this week")
                            .padding(.top, 14)
                    }
                    more(review: review, latest: last, now: now).padding(.top, 20)
                } else {
                    Spacer(minLength: 12).frame(maxHeight: 56)
                    empty
                    Spacer(minLength: 24)
                    more(review: review, latest: nil, now: now)
                }
            } footer: {
                EmptyView()
            }
            .sheet(isPresented: Binding(get: { openNight != nil }, set: { if !$0 { openNight = nil } })) {
                NavigationStack {
                    if let id = openNight, let night = sleep.book.nights.first(where: { $0.id == id }) {
                        NightPage(night: night)
                            .toolbar {
                                ToolbarItem(placement: .topBarLeading) {
                                    Button("Close") { openNight = nil }
                                }
                            }
                    }
                }
            }
        }
    }

    // MARK: One night

    @ViewBuilder
    private func chosen(week: [(day: Date, night: SleepNight?)], day: Int, latest: SleepNight, now: Date) -> some View {
        let entry = week[min(max(day, 0), week.count - 1)]
        VStack(alignment: .leading, spacing: 0) {
            if let night = entry.night {
                QuietNightSummary(night: night, label: night.id == latest.id ? "Last night" : night.title(now: now))
                    .id(night.id)
                    .transition(.opacity)
                Button { openNight = night.id } label: {
                    QuietRow(title: "Full report")
                }
                .buttonStyle(RowPressStyle())
                .padding(.top, 22)
            } else {
                QuietLabel(entry.day.formatted(.dateTime.weekday(.wide)))
                QuietNumber("No data", size: 104).padding(.top, 2).padding(.leading, -4)
                Text("NOCTIS didn’t track a night here.")
                    .font(.subheadline)
                    .foregroundStyle(Ink.secondary)
                    .padding(.top, 6)
            }
        }
    }

    // MARK: Before the first night

    private var empty: some View {
        VStack(alignment: .leading, spacing: 14) {
            QuietLabel("Last night")
            Text("Your first night shows here")
                .font(.system(size: 40, weight: .light))
                .tracking(-1.4)
                .foregroundStyle(Ink.primary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Start sleep on NOCTIS tonight, and your room-sound estimate arrives here in the morning.")
                .font(.body)
                .foregroundStyle(Ink.secondary)
                .fixedSize(horizontal: false, vertical: true)
            QuietButton(title: "Go to Tonight") { actions.tab(.tonight) }.padding(.top, 10)
        }
    }

    // MARK: Behind one line

    private func more(review: WeeklySleepReview, latest: SleepNight?, now: Date) -> some View {
        QuietDisclosure("More") {
            VStack(alignment: .leading, spacing: 28) {
                LabeledSection("Weekly review") { WeeklyReviewCard(review: review) }
                if sleep.book.nights.count > 1 { history(now: now) }
                LabeledSection("External sleep data") { ExternalHealthCard(referenceNight: latest) }
                HowItWorks()
            }
        }
    }

    private func history(now: Date) -> some View {
        LabeledSection("Earlier nights") {
            Tile(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(sleep.book.nights.dropFirst().prefix(30).enumerated()), id: \.element.id) { index, night in
                        if index > 0 { Hairline().padding(.leading, Metric.rowPadding) }
                        Button { openNight = night.id } label: {
                            NightRow(night: night, title: night.title(now: now))
                        }
                        .buttonStyle(RowPressStyle())
                    }
                }
            }
        }
    }
}

/// Seven dots, oldest to newest: the bigger the dot, the more quiet. A ring for a night with nothing, an amber ring on the one
/// that is open.
private struct DayStrip: View {
    let week: [(day: Date, night: SleepNight?)]
    let selected: Int
    let pick: (Int) -> Void

    private func size(_ night: SleepNight) -> CGFloat {
        let minutes = night.observedQuietTime / 60
        return min(max(12 + CGFloat((minutes - 340) / 110) * 22, 12), 34)
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(week.enumerated()), id: \.offset) { index, entry in
                let on = index == selected
                let name = entry.day.formatted(.dateTime.weekday(.wide))
                Button { pick(index) } label: {
                    VStack(spacing: 2) {
                        ZStack {
                            if let night = entry.night {
                                Circle().fill(Ink.primary).frame(width: size(night), height: size(night))
                            } else {
                                Circle().strokeBorder(Ink.tertiary, lineWidth: 1.5).frame(width: 22, height: 22)
                            }
                            if on { Circle().strokeBorder(Quiet.amber, lineWidth: 2).frame(width: 42, height: 42) }
                        }
                        .frame(width: 44, height: 44)
                        Text(entry.day.formatted(.dateTime.weekday(.narrow)))
                            .font(.system(.caption, weight: .semibold))
                            .foregroundStyle(on ? Ink.primary : Ink.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 62)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle(scale: 0.92))
                .accessibilityLabel(name + (entry.night.map { ", " + QuietTime.hoursMinutes($0.observedQuietTime) + " quiet" } ?? ", no data"))
                .accessibilityAddTraits(on ? [.isSelected] : [])
            }
        }
        .padding(.horizontal, -8)
        .animation(Pace.state, value: selected)
    }
}

/// A night in the list: when, observed quiet duration, and a compact room-sound strip.
private struct NightRow: View {
    let night: SleepNight
    let title: String

    private var summaryLine: String {
        if night.hasSleep {
            return sleepDuration(night.observedQuietTime) + " quiet"
        }
        return night.hasObservedData ? "Too little quiet time to estimate" : "No usable readings"
    }

    var body: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).noctis(.label)
                Text(summaryLine)
                    .noctis(.small, .secondary, tabular: true)
            }
            Spacer(minLength: 8)
            RoomActivityStrip(night: night).frame(width: 84, height: 22)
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
                            detail: "Quiet stretches and short bursts estimate rest. Missing slices are never counted as quiet.")
                    Hairline().padding(.leading, Metric.rowInset)
                    RowItem(glyph: .shield, title: "Nothing is recorded",
                            detail: "Every 30 seconds NOCTIS keeps a sound level and a count of bursts. Your phone gets those numbers in the morning.")
                    Hairline().padding(.leading, Metric.rowInset)
                    RowItem(glyph: .device, title: "NOCTIS wakes you gently",
                            detail: "A wake window lets NOCTIS ring early when it hears stirring.")
                    Hairline().padding(.leading, Metric.rowInset)
                    RowItem(glyph: .info, title: "Estimates, not measurements",
                            detail: "NOCTIS is not a medical device and doesn’t diagnose or treat any sleep condition. It does not measure brain sleep stages.")
                }
            }
        }
    }
}
