import SwiftUI
import NoctisCore

/// The quick way to move the next wake: the time in very large numerals with a minus and a plus beside it, five minutes a step.
/// Tapping the time opens the phone's own wheel for a big jump. "All options" opens the full editor (days, sounds, light).
struct WakeSheet: View {
    let alarm: DeviceAlarm
    let isNew: Bool
    let commit: (AlarmSheet.Result) async -> AlarmSaveOutcome
    let allOptions: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var minutes: Int
    @State private var wheel = false
    @State private var busy = false
    @State private var error: String?

    init(alarm: DeviceAlarm, isNew: Bool, commit: @escaping (AlarmSheet.Result) async -> AlarmSaveOutcome, allOptions: @escaping () -> Void) {
        self.alarm = alarm
        self.isNew = isNew
        self.commit = commit
        self.allOptions = allOptions
        _minutes = State(initialValue: alarm.hour * 60 + alarm.minute)
    }

    private var shown: Date {
        let cal = Calendar.current
        return cal.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()) ?? Date()
    }

    private var wheelTime: Binding<Date> {
        Binding(get: { shown }, set: { d in
            let c = Calendar.current.dateComponents([.hour, .minute], from: d)
            minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        })
    }

    private func nudge(_ by: Int) {
        Haptics.selection()
        withAnimation(Pace.state) { minutes = (minutes + by + 1440) % 1440 }
    }

    var body: some View {
        let parts = QuietTime.parts(shown)
        ScrollView {
            VStack(spacing: 0) {
                QuietLabel("Wake time").padding(.top, 30)

                if wheel {
                    DatePicker("Wake time", selection: wheelTime, displayedComponents: .hourAndMinute)
                        .datePickerStyle(.wheel)
                        .labelsHidden()
                        .padding(.top, 8)
                } else {
                    HStack(spacing: 8) {
                        stepButton(symbol: "minus", label: "5 minutes earlier") { nudge(-5) }
                        Button { withAnimation(Pace.state) { wheel = true } } label: {
                            QuietNumber(parts.hm, suffix: parts.ap, size: 84)
                                .contentTransition(.numericText())
                                .frame(maxWidth: .infinity)
                                .frame(minHeight: 104)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Wake time \(QuietTime.short(shown))")
                        .accessibilityHint("Opens the wheel")
                        stepButton(symbol: "plus", label: "5 minutes later") { nudge(5) }
                    }
                    .padding(.top, 8)
                }

                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(Ink.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)

                if let error {
                    Notice(text: error, kind: .error).padding(.top, 12)
                }

                QuietButton(title: "Done", busy: busy) { Task { await save() } }
                    .padding(.top, 26)

                HStack {
                    QuietTextButton(title: wheel ? "Use the buttons" : "Use the wheel", role: .secondary) {
                        withAnimation(Pace.state) { wheel.toggle() }
                    }
                    Spacer()
                    QuietTextButton(title: "All options") { allOptions() }
                }
                .padding(.top, 6)
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Ink.card.ignoresSafeArea())
        .presentationDetents([.height(wheel ? 560 : 430), .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(32)
        .presentationBackground(Ink.card)
    }

    private var subtitle: String {
        var parts: [String] = []
        if alarm.window > 0 {
            parts.append("Window opens " + QuietTime.short(shown.addingTimeInterval(-Double(alarm.window) * 60)))
        }
        parts.append(alarm.daysText)
        return parts.joined(separator: " · ")
    }

    private func stepButton(symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(Ink.primary)
                .frame(width: 56, height: 56)
                .overlay(Circle().strokeBorder(Ink.primary.opacity(0.22), lineWidth: 1.5))
                .frame(width: 60, height: 60)
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle(scale: 0.94))
        .accessibilityLabel(label)
    }

    private func save() async {
        busy = true
        error = nil
        var edited = alarm
        edited.hour = minutes / 60
        edited.minute = minutes % 60
        let outcome = await commit(.save(edited))
        busy = false
        switch outcome {
        case .saved:
            dismiss()
        case .conflict(_, _, let message):
            error = message
        case .failed(let message, _):
            error = message
        }
    }
}
