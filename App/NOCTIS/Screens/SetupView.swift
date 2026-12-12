import SwiftUI
import NoctisCore

/// First run after signing in: link NOCTIS, choose how it talks and what it calls you, pick a voice, connect calendar and email.
struct SetupView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum NameTag: Hashable { case name }
    private static let steps = 4

    @State private var step = LaunchState.current.setupStep
    @State private var forward = true
    @State private var name = ""
    @State private var flow = LinkFlow()
    @State private var hop = 0
    @FocusState private var codeFocus: Bool
    @FocusState private var nameFocus: NameTag?

    var body: some View {
        ZStack {
            PageBackground()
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
        .onChange(of: model.linked) { _, now in
            if now { hop += 1 }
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
                    Glyph(name: .back, size: 22, color: Ink.cream)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .opacity(step > 0 ? 1 : 0)
                .disabled(step == 0)
                .accessibilityLabel("Back")
                .accessibilityHidden(step == 0)
                Spacer()
                Text("Step \(step + 1) of \(Self.steps)").noctis(.small, .muted, tabular: true)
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
            DeviceView(hopSignal: hop, bloom: 0.5)
                .frame(width: 148)
                .frame(maxWidth: .infinity)
                .padding(.top, 4)
            LinkPanel(flow: flow, focus: $codeFocus) { go(1) }
        case 1:
            SunHeadline(before: "How should it", sun: "talk to you?")
            Text("You can change this any time, or just ask NOCTIS to be calmer.")
                .noctis(.body, .muted)
                .fixedSize(horizontal: false, vertical: true)
            NoctisField(title: "What should NOCTIS call you?", text: $name, tag: NameTag.name, focus: $nameFocus,
                        prompt: "Your first name", contentType: .givenName, capitalization: .words, submitLabel: .done) { nameFocus = nil }
            PersonalityPicker(selected: model.local.ai.personality, name: name) { p in
                var ai = model.local.ai
                ai.personality = p
                model.saveAi(ai, confirm: nil)
            }
        case 2:
            SunHeadline(before: "Pick a", sun: "voice.")
            Text("NOCTIS speaks in this voice from your next conversation.")
                .noctis(.body, .muted)
                .fixedSize(horizontal: false, vertical: true)
            VoicePicker(selected: model.local.ai.voice) { v in
                var ai = model.local.ai
                ai.voice = v
                model.saveAi(ai, confirm: nil)
            }
        default:
            SunHeadline(before: "Your day,", sun: "out loud.")
            Text("Connect your calendar and email so NOCTIS can tell you what’s first and send a quick note when you ask.")
                .noctis(.body, .muted)
                .fixedSize(horizontal: false, vertical: true)
            AccountCard(toolkit: .calendar, why: "What’s first in the morning, and plans added by voice.", glyph: .calendar)
            AccountCard(toolkit: .gmail, why: "Short notes to people you choose, read back before sending.", glyph: .mail)
        }
    }

    // MARK: Bottom

    @ViewBuilder private var bottomBar: some View {
        VStack(spacing: 4) {
            switch step {
            case 0:
                if model.linked && !flow.celebrating {
                    PillButton(title: "Continue") { go(1) }
                } else {
                    LinkButton(flow: flow)
                    PillButton(title: "Do this later", kind: .quiet) { go(1) }
                }
            case 1:
                PillButton(title: "Continue") {
                    saveName()
                    go(2)
                }
            case 2:
                PillButton(title: "Continue") {
                    if model.linked { go(3) } else { finish() }
                }
            default:
                PillButton(title: "Finish") { finish() }
                PillButton(title: "Skip for now", kind: .quiet) { finish() }
            }
        }
        .padding(.horizontal, Metric.margin)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background {
            LinearGradient(colors: [Ink.night.opacity(0), Ink.night.opacity(0.94)], startPoint: .top, endPoint: .center)
                .ignoresSafeArea(edges: .bottom)
                .allowsHitTesting(false)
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
            withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.9)) { step = next }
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
