import NoctisCore
import SwiftUI

struct DeviceControls: View {
    @Environment(AppModel.self) private var model
    @Environment(\.noctisActions) private var actions
    @AppStorage("shareWatch") private var shareWatch = false
    @AppStorage("showLiveNight") private var live = false
    @Environment(\.preview) private var preview
    @State private var eyes = 0
    @State private var hop = 0
    @State private var failed = false

    var body: some View {
        Tile {
            VStack(alignment: .leading, spacing: 16) {
                if let state = model.remote, let light = state.brightness, let volume = state.volume,
                   let display = state.display {
                    DeviceSlider(title: "Volume", value: volume, minimum: 0) { send("volume", $0) }
                    DeviceSlider(title: "Brightness", value: light, minimum: 5) { send("brightness", $0) }
                    Text("Night display").noctis(.headline)
                    Segmented(items: ["Eyes", "Dim clock", "Dark"],
                              selection: Binding(get: { display }, set: { send("display", $0) }), title: "Night display")
                    Button("Make NOCTIS hop") { hop += 1; send("hop", 1) }.frame(minHeight: 44)
                } else {
                    Footnote("Live controls need a connected NOCTIS with remote control support.")
                    Button("Check connection") { model.refresh(force: true) }
                }
                if failed { Notice(text: "Change not confirmed. Check NOCTIS and try again.", kind: .error) }
                Hairline()
                if !preview.isOn {
                    Toggle("Apple Watch", isOn: $shareWatch)
                    Footnote("Share your next alarm, tracking status and latest sleep duration with your paired watch. You can start tracking from your wrist.")
                    Toggle("Live Activity during sleep", isOn: $live)
                    Footnote("Show elapsed time and the next alarm on the Lock Screen.")
                }
                Button { actions.tab(.assistant) } label: {
                    HStack {
                        VStack(alignment: .leading) {
                            Text("Voice and personality").noctis(.headline)
                            Text(model.local.ai.personality.rawValue + " · " + model.local.ai.voice.rawValue)
                                .noctis(.small, .secondary)
                        }
                        Spacer()
                        Chevron()
                    }.frame(minHeight: 44).contentShape(Rectangle())
                }
                DisclosureGroup("Preview eyes") {
                    DeviceView(mood: [EyeMood.rest, .curious, .sleep][eyes], hopSignal: hop).frame(width: 120)
                    Segmented(items: ["Awake", "Curious", "Asleep"], selection: $eyes, title: "Expression")
                }
            }.disabled(model.isSavingAlarms)
        }
    }

    private func send(_ key: String, _ value: Int) {
        Task {
            failed = !(await model.control(key, value: value))
            if failed { Haptics.warning() } else { Haptics.selection() }
        }
    }
}

private struct DeviceSlider: View {
    let title: String
    let value: Int
    let minimum: Double
    let commit: (Int) -> Void
    @State private var draft: Double?
    var body: some View {
        let level = draft ?? Double(value)
        VStack(spacing: 4) {
            LabeledContent(title, value: "\(Int(level))%")
            Slider(value: Binding(get: { level }, set: { draft = $0 }), in: minimum...100, step: 1) { editing in
                if !editing, let draft { commit(Int(draft)); self.draft = nil }
            }.accessibilityLabel(title)
                .accessibilityAdjustableAction { direction in
                    let step = direction == .increment ? 5 : -5
                    commit(max(Int(minimum), min(100, Int(level) + step)))
                }
        }
    }
}
