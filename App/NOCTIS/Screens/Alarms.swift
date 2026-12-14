import SwiftUI
import NoctisCore

/// The alarms on NOCTIS. NOCTIS keeps and rings them; the app sets them, and while it tracks your sleep it tells NOCTIS when a
/// light moment comes inside an alarm's wake window.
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
                            var alarm = DeviceAlarm()
                            alarm.tone = 0
                            alarm.sunrise = 10
                            editing = Editing(alarm: alarm, isNew: true)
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
        .sheet(item: $editing) { e in
            AlarmSheet(alarm: e.alarm, isNew: e.isNew) { result in
                if !e.isNew && list.first(where: { $0.id == e.id }) != e.alarm {
                    return false
                }
                var next = list
                switch result {
                case .save(let a):
                    if let i = next.firstIndex(where: { $0.id == a.id }) { next[i] = a } else { next.append(a) }
                    next.sort { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
                case .delete(let id):
                    next.removeAll { $0.id == id }
                }
                return await send(next)
            }
        }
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
                saveTask = Task {
                    try? await Task.sleep(for: .milliseconds(600))
                    guard !Task.isCancelled else { return }
                    await send(next)
                }
            })
    }

    @discardableResult
    private func send(_ next: [DeviceAlarm]) async -> Bool {
        draft = next
        let ok = await model.saveAlarms(next)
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
    let commit: (Result) async -> Bool

    @Environment(\.dismiss) private var dismiss
    @State private var alarm: DeviceAlarm
    @State private var time: Date
    @State private var busy = false
    @State private var unconfirmed = false
    @State private var confirmDelete = false

    init(alarm: DeviceAlarm, isNew: Bool, commit: @escaping (Result) async -> Bool) {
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
        SheetPage(title: isNew ? "New alarm" : "Alarm", onClose: { dismiss() }) {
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
                DayPicker(days: $alarm.days)
            }

            LabeledSection("Sound on NOCTIS") {
                Segmented(items: DeviceAlarm.tones, selection: Binding(
                    get: { alarm.tone ?? 0 }, set: { alarm.tone = $0 }), title: "Alarm sound")
            }
            LabeledSection("Screen glow before alarm") {
                Segmented(items: ["Off", "5 min", "10 min", "20 min"], selection: Binding(
                    get: { DeviceAlarm.lights.firstIndex(of: alarm.sunrise ?? 10) ?? 2 },
                    set: { alarm.sunrise = DeviceAlarm.lights[$0] }), title: "Screen glow")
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

            if unconfirmed {
                Notice(text: "Save wasn’t confirmed. Close this sheet and refresh alarms before editing again.", kind: .error)
            }
            if !isNew {
                PillButton(title: "Delete alarm", kind: .destructive) { confirmDelete = true }
            }
        } bar: {
            SheetBar {
                PillButton(title: isNew ? "Set on NOCTIS" : "Save on NOCTIS", busy: busy) {
                    Task { await run(.save(alarm)) }
                }
            }
        }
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
        let ok = await commit(result)
        busy = false
        unconfirmed = !ok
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
