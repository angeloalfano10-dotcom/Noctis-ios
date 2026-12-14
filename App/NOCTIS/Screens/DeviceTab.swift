import SwiftUI
import NoctisCore

/// NOCTIS itself: tap it and its eyes hop. Below it, in one order: Now, Alarms, Calendar and email, Voice, Privacy, About,
/// Software (when this NOCTIS can update over the internet), and Unlink at the very end.
struct DeviceTab: View {
    @Environment(AppModel.self) private var model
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
        // The title says what the page is for: not the app's name, which the tab already carries.
        TabPage(title: model.linked ? "My NOCTIS" : "Link NOCTIS", path: $path) {
            // While linking, the device is smaller and the page's title does the heading's work, so the six boxes for the code
            // and the button end above the tab bar and can be reached without scrolling.
            hero
            if isLinking {
                VStack(alignment: .leading, spacing: 18) {
                    if let note = model.reachNote, !flow.celebrating { Notice(text: note, kind: .info) }
                    LinkPanel(flow: flow, focus: $codeFocus, showsHeading: false) {}
                    LinkButton(flow: flow)
                }
                yours
            } else {
                linkedContent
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

    // MARK: The window

    /// NOCTIS in the night: its eyes follow a finger, and a tap makes them hop.
    private var hero: some View {
        NightWindow {
            VStack(spacing: 14) {
                DeviceView(mood: model.eyesAsleep ? .sleep : .rest, hopSignal: hop, bloom: 0.55)
                    .frame(maxWidth: isLinking ? 132 : 250)
                    .animation(Pace.page, value: isLinking)
                if !isLinking {
                    VStack(spacing: 6) {
                        if model.boardName != "NOCTIS" {
                            Text(model.boardName).noctis(.hero, .night)
                        }
                        StatusLine(centered: true, onNight: true)
                    }
                }
            }
            .padding(.vertical, isLinking ? 12 : 24)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity)
        }
        // Inside the tab's navigation stack, and on screen whether or not NOCTIS is linked.
        .navigationDestination(for: MainTab.self) { page in
            switch page {
            case .assistant: AssistantTab(pushed: true)
            default: ConnectionsTab(pushed: true)
            }
        }
    }

    // MARK: Linked

    /// One order, one purpose per section: Now, Alarms, Calendar and email, Voice, Privacy, About, and Unlink at the end.
    @ViewBuilder private var linkedContent: some View {
        LabeledSection("Now", detail: "How NOCTIS is right now.") {
            VStack(spacing: 12) {
                Tile(padding: 0) {
                    VStack(spacing: 0) {
                        RowItem(glyph: .voice, title: "Assistant", detail: assistantLine)
                        divider
                        RowItem(glyph: .link, title: "Linked to this phone",
                                detail: model.link.map { $0.linkedAt.formatted(date: .abbreviated, time: .omitted) } ?? "")
                    }
                }
                if model.reach == .offline {
                    Notice(text: Say.noAnswer, kind: .info)
                }
                if model.hasPendingChanges { PendingNote() }
                SmallPill(title: "Check again", busy: model.reach == .checking && model.isRefreshing) { model.refresh(force: true) }
                    .frame(maxWidth: .infinity)
            }
        }

        AlarmsSection()

        LabeledSection("Calendar and email", detail: "What’s first tomorrow, and notes NOCTIS sends for you.") {
            Tile(padding: 0) {
                VStack(spacing: 0) {
                    if nothingConnected {
                        RowItem(glyph: .calendar, title: "No calendar yet", detail: "Connect it to see what’s first.")
                        divider
                    } else {
                        RowItem(glyph: .calendar, title: "Google Calendar", detail: connLine(model.remote?.calendar))
                        divider
                        RowItem(glyph: .mail, title: "Gmail", detail: connLine(model.remote?.gmail))
                        divider
                    }
                    NavigationLink(value: MainTab.connections) {
                        RowItem(glyph: .link, title: nothingConnected ? "Connect" : "Calendar, email and weather",
                                detail: connectionsLine) { Chevron() }
                    }
                    .buttonStyle(RowPressStyle())
                }
            }
        }

        voice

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

        LabeledSection("About", detail: "Things you do on NOCTIS itself.") {
            Tile(padding: 0) {
                VStack(spacing: 0) {
                    RowItem(glyph: .sun, title: "Screen glow", detail: "Its screen can brighten slowly before an alarm. Choose how long in each alarm.")
                    divider
                    RowItem(glyph: .wifi, title: "Wi-Fi", detail: "Swipe up on its face, then tap Wi-Fi. 2.4 GHz networks only.")
                }
            }
        }

        software

        LabeledSection("Unlink", detail: "This phone stops changing NOCTIS. NOCTIS keeps working.") {
            PillButton(title: "Unlink NOCTIS", kind: .destructive, busy: model.isUnlinking) { confirmUnlink = true }
        }
        .padding(.top, 12)
    }

    private var divider: some View { Hairline().padding(.leading, Metric.rowInset) }

    // MARK: Software

    /// NOCTIS's own software: the version, an update when there is one, and a switch for updating by itself.
    @ViewBuilder private var software: some View {
        if let fw = model.firmware {
            LabeledSection("Software", detail: "NOCTIS updates itself when it’s quiet: never near an alarm, never while it listens to your night.") {
                VStack(spacing: 12) {
                    Tile(padding: 0) {
                        VStack(spacing: 0) {
                            RowItem(glyph: .refresh, title: "Version \(fw.version)", detail: softwareLine(fw))
                            divider
                            HStack(spacing: 14) {
                                Text("Update by itself").noctis(.label)
                                Spacer(minLength: 8)
                                Toggle("Update by itself", isOn: Binding(get: { fw.automatic },
                                                                         set: { on in Task { await model.setAutomaticUpdates(on) } }))
                                    .labelsHidden()
                                    .tint(Ink.accent)
                                    .disabled(model.isUpdating)
                            }
                            .padding(.vertical, 10)
                            .padding(.horizontal, Metric.rowPadding)
                        }
                    }
                    if let latest = fw.latest, fw.updateReady {
                        Notice(text: fw.notes.isEmpty ? "Version \(latest) is ready." : "Version \(latest) is ready. \(fw.notes)")
                        if let why = fw.blockedBecause { Notice(text: "Not now: \(why).") }
                        PillButton(title: "Install \(latest)", busy: model.isUpdating) { Task { await model.installUpdate() } }
                            .disabled(fw.blockedBecause != nil || model.isUpdating)
                    }
                    if let note = model.updateNote ?? fw.last { Notice(text: note) }
                    SmallPill(title: "Check for updates", busy: model.isUpdating && !fw.updateReady) { Task { await model.checkForUpdate() } }
                        .frame(maxWidth: .infinity)
                        .disabled(model.isUpdating || fw.working)
                }
            }
        }
    }

    private func softwareLine(_ fw: Firmware) -> String {
        switch fw.phase {
        case .installing: return fw.percent.map { "Installing, \($0) %" } ?? "Installing"
        case .trial: return "Just updated. NOCTIS is making sure it works."
        case .checking: return "Looking for an update"
        default: break
        }
        if fw.needsCable { return "An update is out, but this NOCTIS needs a cable update first." }
        if let latest = fw.latest, fw.updateReady { return "Version \(latest) is ready" }
        guard let checked = fw.checked else { return "Up to date" }
        return "Up to date. Checked " + checked.formatted(.relative(presentation: .numeric, unitsStyle: .wide))
    }

    private var nothingConnected: Bool {
        model.remote?.calendar.linked != true && model.remote?.gmail.linked != true
    }

    // MARK: Voice, and the two pages inside this tab

    private var voice: some View {
        LabeledSection("Voice", detail: "How NOCTIS talks to you, and how to start a conversation.") {
            Tile(padding: 0) {
                VStack(spacing: 0) {
                    NavigationLink(value: MainTab.assistant) {
                        RowItem(glyph: .voice, title: "How it talks", detail: talkLine) { Chevron() }
                    }
                    .buttonStyle(RowPressStyle())
                    divider
                    RowItem(glyph: .quote, title: "Talk to it", detail: "Hold its face, then ask.")
                }
            }
        }
    }

    /// While linking: the two pages, so the owner can set NOCTIS up before the code arrives.
    private var yours: some View {
        LabeledSection("Make it yours") {
            Tile(padding: 0) {
                VStack(spacing: 0) {
                    NavigationLink(value: MainTab.assistant) {
                        RowItem(glyph: .voice, title: "How it talks", detail: talkLine) { Chevron() }
                    }
                    .buttonStyle(RowPressStyle())
                    divider
                    NavigationLink(value: MainTab.connections) {
                        RowItem(glyph: .calendar, title: "Calendar, email and weather", detail: connectionsLine) { Chevron() }
                    }
                    .buttonStyle(RowPressStyle())
                }
            }
        }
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
