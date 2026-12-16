import SwiftUI
import NoctisCore

/// Restore from the saved link and an owner-only board snapshot, never a cached success flag.
struct SetupView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum NameTag: Hashable { case name }
    private static let steps = 3
    @State private var checking = false
    @State private var verified = false
    @State private var attempted = false

    @State private var step = LaunchState.current.setupStep
    @State private var forward = true
    @State private var name = ""
    @State private var flow = LinkFlow()
    @State private var hop = 0
    @FocusState private var codeFocus: Bool
    @FocusState private var nameFocus: NameTag?

    var body: some View {
        ZStack {
            Ink.page.ignoresSafeArea()
            VStack(spacing: 0) {
                topBar
                ZStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 22) { content }
                            .padding(.horizontal, Metric.margin)
                            .padding(.top, 16)
                            .padding(.bottom, 28)
                    }
                    .scrollIndicators(.hidden)
                    .scrollDismissesKeyboard(.interactively)
                    .scrollBounceBehavior(.basedOnSize)
                    .id(step)
                    .transition(reduceMotion ? .opacity : .asymmetric(
                        insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                        removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
                }
                .clipped()
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomBar }
        .onAppear {
            if name.isEmpty { name = model.name }
            if model.linked && step == 0 { step = 1 }
        }
        .task(id: step) {
            if step == 1 && model.linked { await checkBoard() }
        }
        .onChange(of: model.linked) { _, now in
            if now { hop += 1 } else { verified = false; step = 0 }
        }
        .onChange(of: name) { _, now in
            if now.count > AiSettings.nicknameLimit { name = String(now.prefix(AiSettings.nicknameLimit)) }
        }
    }

    // MARK: Top

    private var topBar: some View {
        VStack(spacing: 10) {
            HStack {
                Button { go(step - 1) } label: {
                    Glyph(name: .back, size: 22, color: Ink.accent)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .opacity(step > 0 ? 1 : 0)
                .disabled(step == 0)
                .accessibilityLabel("Back")
                .accessibilityHidden(step == 0)
                Spacer()
                Text("Step \(step + 1) of \(Self.steps)").noctis(.small, .secondary, tabular: true)
                    .accessibilityHidden(true)
            }
            StepBar(count: Self.steps, current: step)
        }
        .padding(.horizontal, Metric.margin - 8)
        .padding(.trailing, 8)
        .padding(.top, 4)
    }

    // MARK: Steps

    @ViewBuilder private var content: some View {
        switch step {
        case 0:
            NightWindow {
                // Small on purpose: this page also holds the heading, the steps, the six boxes and the way to look around, and
                // all of it has to end above the buttons at the bottom.
                DeviceView(hopSignal: hop, bloom: 0.55)
                    .frame(width: 84)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            Footnote("First, choose Wi-Fi on NOCTIS and enter the password there. If joining fails, retry on the device. Finish the alarm step there or choose No alarm to set it here.")
            LinkPanel(flow: flow, focus: $codeFocus, headingSpec: .display) { go(1) }
        case 1:
            PageHeading("Your first alarm", spec: .display)
            if checking {
                ProgressView("Checking owner access and Wi-Fi…")
            } else if verified && model.remote?.alarmOwner != false {
                if model.alarms?.contains(where: { $0.on }) == true {
                    Label("Alarm confirmed on NOCTIS", systemImage: "checkmark.circle")
                }
                AlarmsSection()
                Footnote("Set an alarm here or keep the one already on the device. Alarms work offline.")
            } else if model.remote?.alarmOwner == false {
                Notice(text: "Linked, but this phone isn’t the alarm owner. Ask the owner to authorize this link, then check again.", kind: .info)
            } else if attempted {
                Notice(text: "No board confirmation. Check Wi-Fi on NOCTIS, return to its face and retry. Pairing alone doesn’t grant alarm access.", kind: .error)
            }
            Footnote("NOCTIS checks for the wake word locally. Voice requests use an online service. Start sleep enables room-level tracking. Mute under Settings → Device on NOCTIS.")
        default:
            PageHeading("How should it talk to you?", spec: .display)
            Text("You can change this any time, or just ask NOCTIS to be calmer.")
                .noctis(.body, .secondary)
                .fixedSize(horizontal: false, vertical: true)
            NoctisField(title: "What should NOCTIS call you?", text: $name, tag: NameTag.name, focus: $nameFocus,
                        prompt: "Your first name", contentType: .givenName, capitalization: .words, submitLabel: .done) { nameFocus = nil }
            PersonalityPicker(selected: model.local.ai.personality, name: name) { p in
                var ai = model.local.ai
                ai.personality = p
                model.saveAi(ai, confirm: nil)
            }
            VStack(alignment: .leading, spacing: 12) {
                SectionLabel(title: "Voice")
                VoicePicker(selected: model.local.ai.voice) { v in
                    var ai = model.local.ai
                    ai.voice = v
                    model.saveAi(ai, confirm: nil)
                }
                VoiceSample()
            }
            Footnote("Calendar and email are optional. Connect them later in the app.")
        }
    }

    private func checkBoard() async {
        guard !checking else { return }
        checking = true
        verified = await model.inspect()
        checking = false
        attempted = true
    }

    // MARK: Bottom

    private var bottomBar: some View {
        SheetBar { stepButtons }
    }

    @ViewBuilder private var stepButtons: some View {
        switch step {
        case 0:
            if model.linked && !flow.celebrating {
                PillButton(title: "Continue") { go(1) }
            } else {
                LinkButton(flow: flow)
                PillButton(title: "Explore without linking", kind: .quiet) { model.finishSetup() }
            }
        case 1:
            if verified && model.remote?.alarmOwner != false {
                PillButton(title: "Finish") { model.finishSetup() }
                PillButton(title: "Personalize", kind: .quiet) { go(2) }
            } else {
                PillButton(title: "Check again", busy: checking) { Task { await checkBoard() } }
                PillButton(title: "Continue without an alarm", kind: .quiet) { model.finishSetup() }
            }
        default:
            PillButton(title: "Finish") { finish() }
        }
    }

    // MARK: Moving

    private func go(_ target: Int) {
        let next = min(max(target, 0), Self.steps - 1)
        guard next != step else { return }
        codeFocus = false
        nameFocus = nil
        forward = next > step
        // The screen leaving needs to know which way it goes before it is replaced.
        Task { @MainActor in
            withAnimation(reduceMotion ? Pace.state : Pace.page) { step = next }
        }
    }

    private func saveName() {
        var ai = model.local.ai
        ai.nickname = name.trimmingCharacters(in: .whitespacesAndNewlines)
        model.saveAi(ai, confirm: nil)
    }

    private func finish() {
        saveName()
        model.finishSetup()
    }
}
