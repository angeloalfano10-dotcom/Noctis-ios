import SwiftUI
import NoctisCore

/// NOCTIS stores and rings alarms and evaluates the wake window even without the phone.
struct AlarmsSection: View {
    @Environment(AppModel.self) private var model
    @State private var editing: Editing?
    /// The list as the owner just changed it, shown until NOCTIS answers.
    @State private var draft: [DeviceAlarm]?
    /// Switches flipped quickly one after another become one save.
    @State private var saveTask: Task<Void, Never>?

    struct Editing: Identifiable {
        var alarm: DeviceAlarm
        let isNew: Bool
        var id: String { alarm.id }
        static var newAlarm: Self {
            var alarm = DeviceAlarm()
            alarm.tone = 0
            alarm.sunrise = 10
            return Self(alarm: alarm, isNew: true)
        }
    }

    private var list: [DeviceAlarm] { draft ?? model.alarms ?? [] }

    var body: some View {
        LabeledSection("Alarms", detail: "Set on NOCTIS. Rings even if your phone is off.") {
            if model.alarms == nil {
                Tile(padding: 0) {
                    if model.remote?.boardOffline == true {
                        RowItem(glyph: .moon, title: "Alarms aren’t loaded", detail: Say.noAnswer)
                    } else {
                        RowItem(glyph: .moon, title: "Alarms aren’t loaded yet",
                                detail: "Pull down to try again, or swipe up on NOCTIS’s face to set one there.")
                    }
                }
                SmallPill(title: "Refresh alarms") { model.refresh(force: true) }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    if list.isEmpty {
                        Tile(padding: 0) {
                            RowItem(glyph: .moon, title: "No alarms yet", detail: "Add one and NOCTIS wakes you gradually, with sound and a buzz.")
                        }
                    } else {
                        Tile(padding: 0) {
                            VStack(spacing: 0) {
                                ForEach(Array(list.enumerated()), id: \.element.id) { index, alarm in
                                    if index > 0 { Hairline().padding(.leading, Metric.rowPadding) }
                                    AlarmRow(alarm: alarm, isOn: binding(for: alarm)) {
                                        editing = Editing(alarm: alarm, isNew: false)
                                    }
                                }
                            }
                        }
                    }
                    if list.count < DeviceAlarm.limit {
                        SmallPill(title: list.isEmpty ? "Add an alarm" : "Add another") {
                            editing = .newAlarm
                        }
                    }
                    if model.isSavingAlarms {
                        HStack(spacing: 10) {
                            EyesLoader(width: 34)
                            Text("Saving on NOCTIS").noctis(.small, .secondary)
                        }
                        .accessibilityElement(children: .combine)
                    } else {
                        SmallPill(title: "Refresh alarms") { model.refresh(force: true) }
                    }
                    Footnote("Times follow the clock on NOCTIS.")
                }
                .disabled(model.isSavingAlarms)
                .animation(Pace.page, value: list)
            }
        }
        .sheet(item: $editing) { AlarmEditor(item: $0) }
    }

    private func binding(for alarm: DeviceAlarm) -> Binding<Bool> {
        Binding(
            get: { alarm.on },
            set: { on in
                var next = list
                guard let i = next.firstIndex(where: { $0.id == alarm.id }) else { return }
                next[i].on = on
                // The switch moves at once. The save waits for the owner to stop flipping, and if NOCTIS turns it down the
                // switch goes back to what NOCTIS has, with the reason in the island.
                draft = next
                Haptics.selection()
                saveTask?.cancel()
                let original = model.alarms
                let baseline = model.alarmBaseline
                saveTask = Task {
                    try? await Task.sleep(for: .milliseconds(600))
                    guard !Task.isCancelled else { return }
                    guard original == model.alarms else {
                        draft = nil
                        model.say("Alarms changed on NOCTIS. Check the latest times.")
                        return
                    }
                    await send(next, from: baseline)
                }
            })
    }

    @discardableResult
    private func send(_ next: [DeviceAlarm], from baseline: AlarmBaseline? = nil) async -> Bool {
        draft = next
        let ok = await model.saveAlarms(next, from: baseline)
        if draft == next { draft = nil }
        if ok { Haptics.success() } else { Haptics.warning() }
        return ok
    }
}

/// One alarm: its time large, its days and window under it, and the switch.
private struct AlarmRow: View {
    let alarm: DeviceAlarm
    @Binding var isOn: Bool
    let edit: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: edit) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(AlarmSheet.time(alarm))
                        .font(.system(.largeTitle, design: .rounded, weight: .semibold))
                        .monospacedDigit()
                        .foregroundStyle(alarm.on ? Ink.primary : Ink.secondary)
                    if let tone = alarm.tone {
                        Label(DeviceAlarm.tones[tone], systemImage: "speaker.wave.2")
                            .noctis(.small, .secondary)
                    }
                    if let day = alarm.date, alarm.days.isEmpty {
                        Text("On \(day.prefix(4))-\(day.dropFirst(4).prefix(2))-\(day.suffix(2))").noctis(.small, .secondary)
                    }
                    if alarm.omit != nil { Text("Next occurrence skipped or already rung").noctis(.small, .secondary) }
                    Text(alarm.daysText + (alarm.window > 0 ? ", wakes you up to \(alarm.window) min early" : ""))
                        .noctis(.small, .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(RowPressStyle())
            .accessibilityLabel("\(AlarmSheet.time(alarm)), \(alarm.daysText). \(alarm.windowText)")
            .accessibilityHint("Edits the alarm")
            Toggle("On", isOn: $isOn)
                .labelsHidden()
                .tint(Ink.accent)
                .accessibilityLabel("Alarm at \(AlarmSheet.time(alarm))")
        }
        .padding(.vertical, 10)
        .padding(.horizontal, Metric.rowPadding)
    }
}

/// A new alarm, or one to change: the time, the days, the wake window.
struct AlarmSheet: View {
    enum Result { case save(DeviceAlarm), delete(String) }

    let isNew: Bool
    /// Sends the change to NOCTIS. True when NOCTIS took it.
    let commit: (Result, AlarmBaseline?) async -> Bool

    @Environment(\.dismiss) private var dismiss
    @State private var alarm: DeviceAlarm
    @State private var time: Date
    @State private var busy = false
    @Environment(AppModel.self) private var model
    @State private var failed: Result?
    @State private var reviewed: AlarmBaseline?
    @State private var comparison: AlarmBaseline?
    @State private var preview = SoundPreview()
    @State private var glow = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var confirmDelete = false

    init(alarm: DeviceAlarm, isNew: Bool, commit: @escaping (Result, AlarmBaseline?) async -> Bool) {
        self.isNew = isNew
        self.commit = commit
        _alarm = State(initialValue: alarm)
        _time = State(initialValue: Calendar.current.date(bySettingHour: alarm.hour, minute: alarm.minute, second: 0, of: Date()) ?? Date())
    }

    static func time(_ a: DeviceAlarm) -> String {
        (Calendar.current.date(bySettingHour: a.hour, minute: a.minute, second: 0, of: Date()) ?? Date())
            .formatted(date: .omitted, time: .shortened)
    }

    var body: some View {
        SheetPage(title: isNew ? "New alarm" : "Alarm", onClose: { if !busy { dismiss() } }) {
            DatePicker("Time", selection: $time, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .frame(maxWidth: .infinity)
                .onChange(of: time) { _, t in
                    let c = Calendar.current.dateComponents([.hour, .minute], from: t)
                    alarm.hour = c.hour ?? alarm.hour
                    alarm.minute = c.minute ?? alarm.minute
                }

            LabeledSection("Repeat", trailing: alarm.daysText) {
                VStack(spacing: 12) {
                    Menu {
                        Button("Once") { alarm.days = [] }
                        Button("Weekdays") { alarm.days = [1,2,3,4,5] }
                        Button("Weekends") { alarm.days = [6,7] }
                        Button("Every day") { alarm.days = Array(1...7) }
                    } label: { Label("Repeat presets", systemImage: "repeat").frame(minHeight: 44) }
                    DayPicker(days: $alarm.days)
                }
            }

            LabeledSection("Sound on NOCTIS") {
                Segmented(items: DeviceAlarm.tones, selection: Binding(
                    get: { alarm.tone ?? 0 }, set: { alarm.tone = $0 }), title: "Alarm sound")
                if let tone = alarm.tone {
                    Button { preview.play(tone) } label: {
                        Label("Preview " + DeviceAlarm.tones[tone], systemImage: "play.circle").frame(minHeight: 44)
                    }
                } else { Footnote("Uses the sound selected on NOCTIS.") }
            }
            LabeledSection("Screen glow before alarm") {
                Segmented(items: ["Off", "5 min", "10 min", "20 min"], selection: Binding(
                    get: { DeviceAlarm.lights.firstIndex(of: alarm.sunrise ?? 10) ?? 2 },
                    set: { alarm.sunrise = DeviceAlarm.lights[$0] }), title: "Screen glow")
                if (alarm.sunrise ?? 10) > 0 {
                    Button {
                        glow.toggle()
                    } label: {
                        Label(glow ? "Reset preview" : "Preview glow", systemImage: "sun.max")
                            .foregroundStyle(glow ? Color.black : Color.white)
                            .frame(maxWidth: .infinity, minHeight: 54)
                            .background(glow ? Ink.lamp : Color(hex: 0x141934), in: Capsule())
                            .animation(reduceMotion ? nil : .easeInOut(duration: glow ? 2 : 0.3), value: glow)
                    }
                }
            }
            LabeledSection("Wake window") {
                VStack(alignment: .leading, spacing: 10) {
                    Segmented(items: DeviceAlarm.windows.map { $0 == 0 ? "Off" : "\($0) min" }, selection: windowIndex,
                              title: "Wake window")
                    Footnote(alarm.window == 0
                             ? "NOCTIS rings at the time exactly."
                             : "During a tracked night, NOCTIS may wake you up to \(alarm.window) minutes early, if it hears you stir. Otherwise it rings at the set time.")
                }
            }

            if !isNew {
                PillButton(title: "Delete alarm", kind: .destructive) { confirmDelete = true }
            }
        } bar: {
            SheetBar {
                if let failed {
                    Notice(text: model.alarmConflict ?? "NOCTIS didn’t confirm. Check the connection and return the device to its face.", kind: .error)
                    if let comparison {
                        let current = comparison.alarms.first { $0.id == alarm.id }
                        Text("Device · \(comparison.zone) · revision \(comparison.revision)").noctis(.small, .secondary)
                        if let current {
                            Text("Saved: \(Self.time(current)), \(current.daysText), \(current.on ? "on" : "off")")
                        } else { Text("No matching alarm on the device.") }
                        if current != nil || isNew {
                            Button("Keep draft and use this revision") {
                                reviewed = comparison
                                self.comparison = nil
                                self.failed = nil
                            }.disabled(busy)
                        }
                    }
                    Button("Refresh and compare") {
                        Task {
                            busy = true
                            comparison = nil
                            if await model.inspect() { comparison = model.alarmBaseline }
                            busy = false
                        }
                    }.disabled(busy)
                    if case .delete = failed { Footnote("Confirm Delete again after reviewing the device.") }
                }
                if alarm.window > 0 {
                    let earliest = time.addingTimeInterval(-60 * Double(alarm.window))
                    Text("With tracking: " + earliest.formatted(date: .omitted, time: .shortened) + " – " +
                         time.formatted(date: .omitted, time: .shortened)).noctis(.small, .secondary)
                }
                PillButton(title: isNew ? "Set on NOCTIS" : "Save on NOCTIS", busy: busy) {
                    Task { await run(.save(alarm)) }
                }
            }
        }
        .disabled(busy)
        .onDisappear { preview.stop() }
        .interactiveDismissDisabled(busy)
        .confirmationDialog("Delete this alarm?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { Task { await run(.delete(alarm.id)) } }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var windowIndex: Binding<Int> {
        Binding(
            get: { DeviceAlarm.windows.firstIndex(of: alarm.window) ?? 0 },
            set: { alarm.window = DeviceAlarm.windows[$0] })
    }

    private func run(_ result: Result) async {
        busy = true
        comparison = nil
        let ok = await commit(result, reviewed)
        busy = false
        failed = ok ? nil : result
        if ok { dismiss() }
    }
}

/// The seven days as round buttons, Monday first. None picked means once.
private struct DayPicker: View {
    @Binding var days: [Int]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...7, id: \.self) { d in
                let on = days.contains(d)
                Button {
                    Haptics.selection()
                    if on { days.removeAll { $0 == d } } else { days = (days + [d]).sorted() }
                } label: {
                    Text(String(DeviceAlarm.shortDay(d).prefix(1)))
                        .noctis(.headline, on ? .onAccent : .primary)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Circle().fill(on ? Ink.accent : Ink.fill))
                }
                .buttonStyle(PressStyle(scale: 0.92))
                .accessibilityLabel(Calendar.current.weekdaySymbols[d % 7])
                .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            }
        }
        .animation(Pace.state, value: days)
    }
}

struct AlarmEditor: View {
    @Environment(AppModel.self) private var model
    let item: AlarmsSection.Editing
    @State private var baseline: AlarmBaseline?

    var body: some View {
        AlarmSheet(alarm: item.alarm, isNew: item.isNew) { result, reviewed in
            let source = reviewed ?? baseline
            guard var list = source?.alarms ?? model.alarms else { return false }
            if let reviewed, let baseline, reviewed.channel != baseline.channel {
                model.say("Device changed. Reopen this alarm.")
                return false
            }
            let current = list.first { $0.id == item.id }
            switch result {
            case .save(let alarm):

                guard current == (item.isNew ? nil : item.alarm) || (reviewed != nil && current != nil) else {
                    model.say("Alarm changed on NOCTIS. Reopen it to see the new time.")
                    return false
                }
                list.removeAll { $0.id == alarm.id }
                list.append(alarm)
                list.sort { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
            case .delete(let id):
                if current == nil { return true }
                guard current == item.alarm || reviewed != nil else { return false }
                list.removeAll { $0.id == id }
            }
            let ok = await model.saveAlarms(list, from: source)
            if ok { Haptics.success() } else { Haptics.warning() }
            return ok
        }
        .onAppear { if baseline == nil { baseline = model.alarmBaseline } }
    }
}

struct AlarmOccurrence: Identifiable {
    let alarm: DeviceAlarm
    let at: Date
    var id: String { alarm.id }
}

struct OccurrenceEditor: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let item: AlarmOccurrence
    @State private var time: Date
    @State private var failed = false
    init(item: AlarmOccurrence) {
        self.item = item
        _time = State(initialValue: item.at)
    }
    var body: some View {
        SheetPage(title: "Change once", onClose: { dismiss() }) {
            Text(item.at.formatted(date: .complete, time: .omitted)).noctis(.headline)
            DatePicker("New time", selection: $time, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
            Footnote("NOCTIS skips this occurrence and adds a one-time alarm for the same date. The usual schedule resumes afterwards.")
            if failed { Notice(text: "Couldn’t confirm. Choose a future time and check the alarm on NOCTIS.", kind: .error) }
        } bar: {
            SheetBar {
                PillButton(title: "Change once", busy: model.isSavingAlarms) {
                    Task {
                        var calendar = Calendar.current
                        if let zone = item.alarm.zone.flatMap(TimeZone.init(identifier:)) { calendar.timeZone = zone }
                        let minutes = calendar.component(.hour, from: time) * 60 + calendar.component(.minute, from: time)
                        let ok = await model.control("exception", value: minutes, occurrence: (item.alarm, item.at))
                        if ok { Haptics.success(); dismiss() } else { failed = true }
                    }
                }.disabled(time <= Date() || time == item.at)
            }
        }
        .environment(\.timeZone, item.alarm.zone.flatMap(TimeZone.init(identifier:)) ?? .current)
    }
}
