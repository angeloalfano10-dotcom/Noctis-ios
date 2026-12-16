import SwiftUI
import NoctisCore

/// NOCTIS itself: tap it and its eyes hop. Below it, in one order: Now, Alarms, Calendar and email, Voice, Privacy, About,
/// and Unlink at the very end.
struct DeviceTab: View {
    @Environment(AppModel.self) private var model
    @Environment(SleepSession.self) private var sleep
    @Environment(\.noctisActions) private var actions
    /// The pages opened inside this tab: how it talks, and calendar and email.
    @Binding var path: [MainTab]

    @State private var hop = 0
    @State private var flow = LinkFlow()
    @State private var confirmUnlink = false
    @State private var showSharing = false
    @State private var promisesOpen = false
    @FocusState private var codeFocus: Bool

    /// Asking for the code (or just done with it), rather than showing how NOCTIS is.
    private var isLinking: Bool { !model.linked || flow.celebrating }

    var body: some View {
        NavigationStack(path: $path) {
            QuietScreen(title: model.linked ? "NOCTIS" : "Link NOCTIS") {
                hero
                if isLinking {
                    VStack(alignment: .leading, spacing: 18) {
                        if let note = model.reachNote, !flow.celebrating { Notice(text: note, kind: .info) }
                        LinkPanel(flow: flow, focus: $codeFocus, showsHeading: false) {}
                        LinkButton(flow: flow)
                    }
                    .padding(.top, 20)
                    yours.padding(.top, 28)
                } else {
                    linkedContent
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            // Inside the tab's navigation stack, and on screen whether or not NOCTIS is linked.
            .navigationDestination(for: MainTab.self) { page in
                switch page {
                case .assistant: AssistantTab(pushed: true)
                default: ConnectionsTab(pushed: true)
                }
            }
        }
        .sheet(isPresented: $showSharing) { ShareConsentSheet(mode: .review) }
        .onChange(of: model.linked) { _, now in if now { hop += 1 } }
        .confirmationDialog("Unlink NOCTIS?", isPresented: $confirmUnlink, titleVisibility: .visible) {
            Button("Unlink", role: .destructive) { Task { await model.unlink() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This phone stops changing NOCTIS’s settings. NOCTIS keeps working and keeps what you told it. To have it forget that too, turn off sharing under Privacy. You can link again with a new code.")
        }
    }

    // MARK: The device

    /// NOCTIS on the page: its eyes follow a finger, and a tap makes them hop. Under it, its name and how it is.
    private var hero: some View {
        VStack(spacing: 14) {
            DeviceView(mood: model.eyesAsleep ? .sleep : .rest, hopSignal: hop, bloom: 0.45)
                .frame(maxWidth: isLinking ? 150 : 230)
                .animation(Pace.page, value: isLinking)
            if !isLinking {
                VStack(spacing: 8) {
                    Text(model.boardName)
                        .font(.system(.title2, weight: .semibold))
                        .tracking(-0.4)
                        .foregroundStyle(Ink.primary)
                    StatusLine(centered: true)
                }
            }
        }
        .padding(.top, isLinking ? 4 : 16)
        .frame(maxWidth: .infinity)
    }

    // MARK: Linked

    /// Three plain rows, then the alarms, the privacy, and the rest behind one line.
    @ViewBuilder private var linkedContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            if model.reach == .offline { Notice(text: Say.noAnswer, kind: .info) }
            if model.hasPendingChanges { PendingNote() }
        }
        .padding(.top, model.reach == .offline || model.hasPendingChanges ? 16 : 0)

        VStack(spacing: 0) {
            NavigationLink(value: MainTab.assistant) {
                QuietRow(title: "Voice", value: personalityLine)
            }
            .buttonStyle(RowPressStyle())
            NavigationLink(value: MainTab.connections) {
                QuietRow(title: "Calendar", value: calendarLine)
            }
            .buttonStyle(RowPressStyle())
            Button { actions.editAlarm(sleep.nextAlarm?.alarm) } label: {
                QuietRow(title: "Alarm sound", value: toneLine)
            }
            .buttonStyle(RowPressStyle())
            .overlay(alignment: .bottom) { Hairline() }
        }
        .padding(.top, 36)

        AlarmsSection().padding(.top, 36)

        privacy.padding(.top, 36)

        QuietDisclosure("Device help") {
            VStack(alignment: .leading, spacing: 28) {
                Tile(padding: 0) {
                    VStack(spacing: 0) {
                        RowItem(glyph: .link, title: "Linked to this phone",
                                detail: model.link.map { $0.linkedAt.formatted(date: .abbreviated, time: .omitted) } ?? "")
                        divider
                        RowItem(glyph: .voice, title: "Assistant", detail: assistantLine)
                        divider
                        RowItem(glyph: .sun, title: "Screen glow", detail: "Its screen can brighten slowly before an alarm. Choose how long in each alarm.")
                        divider
                        RowItem(glyph: .wifi, title: "Wi-Fi", detail: "Swipe up on its face, then tap Wi-Fi. 2.4 GHz networks only.")
                    }
                }
                SmallPill(title: "Check again", busy: model.reach == .checking && model.isRefreshing) { model.refresh(force: true) }
                LabeledSection("Unlink", detail: "This phone stops changing NOCTIS. NOCTIS keeps working.") {
                    PillButton(title: "Unlink NOCTIS", kind: .destructive, busy: model.isUnlinking) { confirmUnlink = true }
                }
            }
        }
        .padding(.top, 28)

        Spacer(minLength: 28)
        Text("Own your off hours.")
            .font(.custom("Manrope-SemiBold", size: 13, relativeTo: .footnote))
            .tracking(0.3)
            .foregroundStyle(Ink.secondary)
            .frame(maxWidth: .infinity)
            .padding(.top, 20)
    }

    private var privacy: some View {
        LabeledSection("Privacy", detail: "What NOCTIS keeps, who receives it, and how to stop it.") {
            VStack(spacing: 12) {
                Tile(padding: 0) {
                    VStack(spacing: 0) {
                        PrivacyNoticeRow()
                        divider
                        Button { showSharing = true } label: {
                            RowItem(glyph: .lock, title: "Sharing", detail: model.sharingAllowed ? "On" : "Off") { Chevron() }
                        }
                        .buttonStyle(RowPressStyle())
                    }
                }
                Tile(padding: 0) {
                    DropdownRow(glyph: .shield, title: "What NOCTIS promises", open: $promisesOpen) {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(Array(Self.promises.enumerated()), id: \.offset) { _, promise in
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(promise.title).noctis(.label)
                                    Text(promise.detail).noctis(.small, .secondary).fixedSize(horizontal: false, vertical: true)
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Metric.rowPadding)
                    }
                }
            }
        }
    }

    private var divider: some View { Hairline().padding(.leading, Metric.rowInset) }

    private var nothingConnected: Bool {
        model.remote?.calendar.linked != true && model.remote?.gmail.linked != true
    }

    /// While linking: the two pages, so the owner can set NOCTIS up before the code arrives.
    private var yours: some View {
        VStack(spacing: 0) {
            NavigationLink(value: MainTab.assistant) {
                QuietRow(title: "Voice", value: personalityLine)
            }
            .buttonStyle(RowPressStyle())
            NavigationLink(value: MainTab.connections) {
                QuietRow(title: "Calendar", value: calendarLine)
            }
            .buttonStyle(RowPressStyle())
            .overlay(alignment: .bottom) { Hairline() }
        }
    }

    private var personalityLine: String { model.local.ai.personality.rawValue }

    private var calendarLine: String {
        if model.remote?.calendar.linked == true { return "Connected" }
        if model.appleCalendarOn { return "On this phone" }
        return "Not connected"
    }

    private var toneLine: String {
        guard let tone = sleep.nextAlarm?.alarm.tone, DeviceAlarm.tones.indices.contains(tone) else { return DeviceAlarm.tones[0] }
        return DeviceAlarm.tones[tone]
    }

    private var talkLine: String {
        let ai = model.local.ai
        return "\(ai.personality.rawValue), \(VoicePicker.gender(ai.voice).lowercased()) voice"
    }

    private var connectionsLine: String {
        var parts: [String] = []
        if model.remote?.calendar.linked == true { parts.append("Calendar") }
        if model.remote?.gmail.linked == true { parts.append("Gmail") }
        if let place = model.local.place { parts.append(place.name) }
        return parts.isEmpty ? "Nothing connected yet" : parts.joined(separator: ", ")
    }

    private var assistantLine: String {
        guard let remote = model.remote else { return "Unknown" }
        return remote.assistant ? "Ready to talk" : "Resting. It wakes when NOCTIS is online."
    }

    private func connLine(_ conn: Conn?) -> String {
        guard let conn else { return "Unknown" }
        return conn.linked ? (conn.account.isEmpty ? "Connected" : conn.account) : "Not connected"
    }

    private static let promises: [(title: String, detail: String)] = [
        ("Your phone stays quiet", "NOCTIS measures room sound during a tracked night. Only numbers leave the device for your sleep report."),
        ("Shared only when you agree", "What you set up here goes to NOCTIS’s online services after you say yes. You can take that back in your profile."),
        ("Nothing to scroll", "No feeds, no social apps and no notifications."),
        ("Estimates, labelled", "Room-sound reports show observed quiet time, bursts and missing gaps, never sleep stages or medical claims."),
        ("Not a medical device", "NOCTIS doesn’t diagnose or treat any sleep condition."),
    ]
}
