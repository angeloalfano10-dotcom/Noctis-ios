import SwiftUI
import NoctisCore

struct TonightTab: View {
    @Environment(AppModel.self) private var model
    @Environment(SleepSession.self) private var sleep
    @Environment(\.noctisNow) private var adjustNow
    @Environment(\.noctisActions) private var actions
    @State private var starting = false
    @State private var editing: AlarmsSection.Editing?
    @State private var exception: AlarmOccurrence?
    @State private var skip: AlarmOccurrence?

    var body: some View {
        TabPage(title: "Tonight") {
            TimelineView(.everyMinute) { tick in
                let now = adjustNow(tick.date)
                let hour = Calendar.current.component(.hour, from: now)
                VStack(alignment: .leading, spacing: 16) {
                    hero(now, hour)
                    TomorrowPlanner(now: now)
                    if hour >= 6 && hour < 18 {
                        lastNight
                        agenda(now, tomorrow: false)
                        if hour >= 12 {
                            HStack {
                                Button("Controls") { actions.tab(.device) }
                                Spacer()
                                Button("Assistant") { actions.tab(.assistant) }
                            }.frame(minHeight: 44)
                        }
                        bedtime
                    } else {
                        bedtime
                        lastNight
                        agenda(now, tomorrow: hour >= 18)
                    }
                    if model.hasPendingChanges { PendingNote() }
                }
                .onChange(of: hour) { model.refresh(force: true) }
            }
        }
        .sheet(item: $editing) { AlarmEditor(item: $0) }
        .sheet(item: $exception) { OccurrenceEditor(item: $0) }
        .confirmationDialog("Skip this alarm once?", isPresented: Binding(get: { skip != nil },
            set: { if !$0 { skip = nil } }), titleVisibility: .visible, presenting: skip) { item in
            Button("Skip once", role: .destructive) {
                Task { await model.control("exception", value: -1, occurrence: (item.alarm, item.at)) }
            }
        } message: { item in
            Text(item.at.formatted() + " will be skipped. Your repeat schedule stays the same.")
        }
    }

    private func hero(_ now: Date, _ hour: Int) -> some View {
        NightWindow {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Words.greeting(at: now) + (model.name.isEmpty ? "" : ", " + model.name))
                            .noctis(.headline, .night)
                        StatusLine(onNight: true)
                        LivePhase()
                    }
                    Spacer()
                    DeviceView(mood: model.currentEyes(mood(hour)), wakeUp: hour >= 6 && hour < 12,
                               hopSignal: model.alarmFeedback, bloom: 0.55, tapped: model.nudge).frame(width: 82)
                }
                if let next = sleep.nextAlarm {
                    Button {
                        editing = .init(alarm: next.alarm, isNew: false)
                    } label: {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(next.at.formatted(.dateTime.weekday(.wide).month(.abbreviated).day()))
                                .noctis(.small, .nightSecondary)
                            HStack {
                                Text(next.at.formatted(date: .omitted, time: .shortened))
                                    .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                                    .monospacedDigit().foregroundStyle(.white)
                                Image(systemName: "pencil").foregroundStyle(Ink.lamp)
                            }
                            Text(countdown(next.at, now)).noctis(.label, .night)
                            if next.alarm.window > 0 {
                                let earliest = next.at.addingTimeInterval(-60 * Double(next.alarm.window))
                                Text("With tracking, as early as " + earliest.formatted(date: .omitted, time: .shortened))
                                    .noctis(.small, .nightSecondary)
                            }
                        }.frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityHint("Edit alarm")
                        .accessibilityIdentifier("edit-next-alarm")
                        .disabled(model.isSavingAlarms)
                    if !next.alarm.days.isEmpty && model.remote?.brightness != nil {
                        let item = AlarmOccurrence(alarm: next.alarm, at: next.at)
                        HStack {
                            if (model.alarms?.count ?? 0) < DeviceAlarm.limit {
                                Button("Change once") { exception = item }
                            } else {
                                Text("8 alarms · list full").noctis(.small, .nightSecondary)
                            }
                            Spacer()
                            Button("Skip once") { skip = item }
                        }.tint(Ink.lamp).frame(minHeight: 44).disabled(model.isSavingAlarms)
                    }
                } else if let list = model.alarms {
                    Button(list.count < DeviceAlarm.limit ? "Set an alarm" : "Manage alarms") {
                        if list.count < DeviceAlarm.limit { editing = .newAlarm }
                        else { actions.tab(.device) }
                    }.tint(Ink.lamp).frame(minHeight: 44)
                } else if model.linked {
                    Text("Alarms haven’t synced").noctis(.headline, .night)
                }
                if model.isSavingAlarms {
                    ProgressView("Waiting for NOCTIS").frame(minHeight: 44)
                } else if model.linked {
                    Button { model.refresh(force: true) } label: {
                        Label(confirmation(now), systemImage: "arrow.clockwise").noctis(.footnote, .nightSecondary)
                            .frame(minHeight: 44)
                    }
                }
            }.padding(.horizontal, 20).padding(.vertical, 10)
        }
    }

    private func confirmation(_ now: Date) -> String {
        if model.remote?.boardOffline == true || model.reach == .offline { return model.alarmsConfirmedAt.map { "Offline · Last confirmed " + Words.ago($0, now: now) } ?? "Offline · Check NOCTIS" }
        if let confirmed = model.alarmsConfirmedAt, model.remote?.bedside == true {
            return "Last confirmed " + Words.ago(confirmed, now: now)
        }
        return "Refresh NOCTIS"
    }

    private func mood(_ hour: Int) -> EyeMood {
        if starting || sleep.state == .tracking { return .sleep }
        if model.remote?.boardOffline == true || model.reach == .offline { return .concerned }
        if hour < 6 || hour >= 21 { return .drowsy }
        return hour >= 12 && hour < 18 ? .curious : .rest
    }

    private func countdown(_ date: Date, _ now: Date) -> String {
        let mins = max(0, Int(ceil(date.timeIntervalSince(now) / 60)))
        if mins >= 1440 { return "\(mins / 1440)d \(mins % 1440 / 60)h until alarm" }
        return "\(mins / 60)h \(mins % 60)m until alarm"
    }

    @ViewBuilder private var bedtime: some View {
        if let error = sleep.syncError { Notice(text: error, kind: .error) }
        if sleep.state == .tracking {
            PillButton(title: "Return to sleep mode") { actions.resume() }
        } else if model.remote?.micMuted == true {
            Footnote("Software mute is on. To track room levels, turn the microphone on under Settings → Device on NOCTIS.")
        } else if sleep.canStart {
            PillButton(title: "Start sleep on NOCTIS", icon: .glyph(.moon), busy: starting) {
                starting = true
                Task {
                    await sleep.start()
                    starting = false
                    if sleep.syncError == nil { Haptics.success() } else { Haptics.warning() }
                }
            }
            RoutineSummary()
            if sleep.book.latest == nil {
                Footnote("You can leave your phone outside the bedroom. Open the app in the morning to sync.")
            }
        } else if !model.linked {
            PillButton(title: "Link NOCTIS") { actions.tab(.device) }
        } else {
            Footnote("Swipe down on NOCTIS to start sleep offline. Return here to sync.")
        }
    }

    @ViewBuilder private var lastNight: some View {
        if let night = sleep.book.latest {
            Button { actions.tab(.sleep) } label: {
                Tile {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(night.title(now: adjustNow(Date()))).noctis(.small, .secondary)
                            Text(night.hasSleep ? sleepDuration(night.asleep) + " asleep" : "Too little sleep to estimate")
                                .noctis(.headline, .primary, tabular: true)
                            Text("View sleep stats").noctis(.small, .accent)
                        }
                        Spacer()
                        PhaseStrip(night: night).frame(width: 68, height: 28)
                        Chevron()
                    }
                }
            }.buttonStyle(PressStyle(scale: 0.98)).accessibilityIdentifier("last-night-stats")
        }
    }

    private func agenda(_ now: Date, tomorrow: Bool) -> some View {
        let cal = Calendar.current
        let date = tomorrow ? now : (cal.date(byAdding: .day, value: -1, to: now) ?? now)
        let key = Words.tomorrowKey(from: date)
        let clock = String(format: "%02d:%02d", cal.component(.hour, from: now), cal.component(.minute, from: now))
        return LabeledSection(tomorrow ? "Tomorrow morning" : "Today") {
            Tile {
                VStack(alignment: .leading, spacing: 12) {
                    if let m = model.morning, let day = model.forecastDay,
                       cal.isDate(day, inSameDayAs: cal.date(byAdding: .day, value: 1, to: date) ?? now) {
                        MorningRow(glyph: .sun, title: "\(m.tempAt7)° at \(model.forecastHour):00 · \(m.words)",
                                   detail: Words.weatherDetail(m) + " · " + m.place)
                    } else if model.weatherState == .noPlace {
                        Button("Choose forecast location", action: actions.place)
                    } else if model.weatherState == .loading { ProgressView("Checking forecast") }
                    else { Button("Retry forecast") { model.refresh(force: true) } }
                    Hairline()
                    if !model.appleCalendarOn && model.remote?.calendar.linked != true {
                        Button("Connect a calendar") { actions.tab(.connections) }
                    } else if let events = model.events {
                        let upcoming = events.filter { tomorrow || $0.allDay || $0.time >= clock }
                        if let event = Words.firstEvent(on: key, in: upcoming) {
                            MorningRow(glyph: .calendar, title: event.title, detail: event.time)
                        } else { Text("No upcoming plans").noctis(.small, .secondary) }
                    } else if model.reach == .offline { Text("Calendar offline") }
                    else { ProgressView("Checking calendar") }
                }
            }
        }
    }
}

struct Suggestions: View {
    @Environment(AppModel.self) private var model
    @Environment(\.noctisActions) private var actions
    @Environment(\.preview) private var preview
    @State private var previewHidden = false
    @AppStorage("noctis.hideSuggestions") private var hidden = false
    var body: some View {
        checklist
        LabeledSection("Try saying") { phrases }
    }
    private struct SetupItem: Identifiable {
        let title: String
        let glyph: GlyphData.Name
        let done: Bool
        let tab: MainTab
        var id: String { title }
    }

    private var items: [SetupItem] {
        [SetupItem(title: "Link your NOCTIS", glyph: .device, done: model.linked, tab: .device),
         SetupItem(title: "Connect a calendar", glyph: .calendar, done: model.appleCalendarOn || model.remote?.calendar.linked == true, tab: .connections),
         SetupItem(title: "Connect Gmail for notes", glyph: .mail, done: model.remote?.gmail.linked == true, tab: .connections),
         SetupItem(title: "Add people NOCTIS can email", glyph: .people, done: !model.local.contacts.isEmpty, tab: .connections),
         SetupItem(title: "Tell NOCTIS about you", glyph: .person, done: !model.local.ai.about.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, tab: .assistant)]
    }

    @ViewBuilder private var checklist: some View {
        let all = items
        let left = all.filter { !$0.done }
        if !left.isEmpty && !(preview.isOn ? previewHidden : hidden) {
            LabeledSection("Make NOCTIS yours", trailing: "\(all.count - left.count) of \(all.count)") {
                Button("Dismiss suggestions") { if preview.isOn { previewHidden = true } else { hidden = true } }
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


private struct TomorrowPlanner: View {
    @Environment(AppModel.self) private var model
    let now: Date
    @State private var travel = ""
    @State private var preparation = 45
    @State private var goal: Int?
    @State private var dismissedEvent: String?
    @State private var inputEvent: String?
    @State private var reviewing: BedtimePlan?
    @State private var baseline: AlarmBaseline?
    @State private var draftID = DeviceAlarm().id
    @State private var saving = false
    @State private var message = ""

    private func localTime(_ date: Date, zone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.timeZone = zone
        formatter.dateFormat = "EEE HH:mm"
        return formatter.string(from: date)
    }

    var body: some View {
        if let zone = model.remote?.boardZone.flatMap(TimeZone.init(identifier:)), let events = model.events {
            if let event = BedtimePlan.firstEvent(events, now: now, zone: zone) {
                if dismissedEvent != event.id {
                    Tile {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Plan for tomorrow").noctis(.headline)
                            Text("\(event.title) · \(event.time)").noctis(.body)
                            Footnote("Device time · \(zone.identifier)")
                            if let plan = reviewing {
                                Text("Travel \(plan.travel) min · Get ready \(plan.preparation) min · Sleep \(plan.goal / 60) h \(plan.goal % 60) min")
                                times(plan)
                                Footnote("Adds a one-time alarm. Your other alarms will still ring.")
                                PillButton(title: "Save alarm on NOCTIS", busy: saving) {
                                    Task { await save(plan) }
                                }.disabled(saving || model.reach != .online || model.remote?.boardOffline == true)
                                Button("Adjust") { reviewing = nil; message = "" }.disabled(saving)
                            } else {
                                HStack {
                                    Text("Travel (min)")
                                    Spacer()
                                    TextField("Enter time", text: $travel)
                                        .keyboardType(.numberPad).multilineTextAlignment(.trailing)
                                        .accessibilityLabel("Travel in minutes")
                                }
                                Footnote("Enter 0 if you won’t travel.")
                                Stepper("Get ready · \(preparation) min", value: $preparation, in: 0...240, step: 5)
                                let minutes = goal ?? model.local.ritual.goal
                                Stepper("Sleep · \(minutes / 60) h \(minutes % 60) min",
                                        value: Binding(get: { minutes }, set: { goal = $0 }), in: 60...960, step: 15)
                                if let plan = BedtimePlan(events: events, now: now, zone: zone,
                                                          travel: Int(travel), preparation: preparation, goal: minutes) {
                                    times(plan)
                                    if model.remote?.datedAlarms != true {
                                        Footnote("Saving by date needs an updated board and bridge. You can still use these times.")
                                    } else if (model.alarms?.count ?? 0) >= DeviceAlarm.limit {
                                        Footnote("All eight alarm slots are in use. Free one to add this plan.")
                                    } else {
                                        Button("Accept and review") {
                                            baseline = model.alarmBaseline
                                            reviewing = plan
                                            message = ""
                                        }.disabled(model.alarmBaseline == nil)
                                    }
                                } else if !travel.isEmpty {
                                    Footnote("Check the travel time and wake time. Past or ambiguous wake times can’t be saved.")
                                }
                            }
                            if !message.isEmpty { Text(message).noctis(.small, .secondary) }
                            Button("Keep current") { dismissedEvent = event.id; reviewing = nil }.disabled(saving)
                        }
                    }
                    .onAppear {
                        if inputEvent != event.id { reset(); inputEvent = event.id }
                    }
                    .onChange(of: event.id) { _,id in reset(); inputEvent = id }
                    .onChange(of: zone.identifier) { _,_ in reset() }
                }
            } else {
                Footnote("No timed event tomorrow. Your alarms stay as they are.")
            }
        }
    }

    private func times(_ plan: BedtimePlan) -> some View {
        VStack(alignment: .leading) {
            Text("Bedtime · " + localTime(plan.bedtime, zone: plan.zone))
            Text("Wake · " + localTime(plan.wake, zone: plan.zone))
            if plan.bedtime < now { Footnote("The full sleep goal no longer fits tonight.") }
        }.monospacedDigit()
    }

    private func reset() {
        travel = ""
        reviewing = nil
        baseline = nil
        message = ""
        draftID = DeviceAlarm().id
    }

    private func save(_ plan: BedtimePlan) async {
        guard !saving, let baseline, plan.wake > Date(), plan.zone.identifier == baseline.zone,
              BedtimePlan.firstEvent(model.events ?? [], now: Date(), zone: plan.zone) == plan.event else {
            message = "The event or time changed. Adjust your plan."
            return
        }
        let alarm = plan.alarm(id: draftID)
        guard !baseline.alarms.contains(where: {
            $0.on && $0.next(after: Date()) == plan.wake
        }) else { message = "An alarm is already set for this time."; return }
        saving = true
        defer { saving = false }
        if await model.saveAlarms(baseline.alarms + [alarm], from: baseline, datedID: draftID) {
            dismissedEvent = plan.event.id
            reset()
        } else {
            message = model.alarmConflict ?? "Alarm unconfirmed. Refresh and review the plan."
        }
    }
}
