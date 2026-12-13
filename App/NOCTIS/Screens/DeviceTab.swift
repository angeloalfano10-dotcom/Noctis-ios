import SwiftUI
import NoctisCore

/// NOCTIS itself: tap it and its eyes hop. Below it, how it is, what to do on the device, and what it promises.
struct DeviceTab: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    @State private var hop = 0
    @State private var flow = LinkFlow()
    @State private var confirmUnlink = false
    @FocusState private var codeFocus: Bool

    /// Asking for the code (or just done with it), rather than showing how NOCTIS is.
    private var isLinking: Bool { !model.linked || flow.celebrating }

    var body: some View {
        // The title says what the page is for: not the app's name, which the tab already carries.
        TabPage(title: model.linked ? "My NOCTIS" : "Link NOCTIS") {
            // While linking, the device is smaller and the page's title does the heading's work, so the six boxes for the code
            // and the button end above the tab bar and can be reached without scrolling.
            hero
            if isLinking {
                VStack(alignment: .leading, spacing: 18) {
                    if let note = model.reachNote, !flow.celebrating { Notice(text: note, kind: .info) }
                    LinkPanel(flow: flow, focus: $codeFocus, showsHeading: false) {}
                    LinkButton(flow: flow)
                }
            } else {
                linkedContent
            }
        }
        .onChange(of: model.linked) { _, now in if now { hop += 1 } }
        .confirmationDialog("Unlink NOCTIS?", isPresented: $confirmUnlink, titleVisibility: .visible) {
            Button("Unlink", role: .destructive) { Task { await model.unlink() } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This phone stops changing NOCTIS’s settings. NOCTIS keeps working and keeps what you told it. To have it forget that too, turn off sharing in your profile. You can link again with a new code.")
        }
    }

    // MARK: The window

    /// NOCTIS in the night: its eyes follow a finger, and a tap makes them hop.
    private var hero: some View {
        NightWindow {
            VStack(spacing: 14) {
                DeviceView(mood: model.eyesAsleep ? .sleep : .rest, hopSignal: hop, bloom: 0.55)
                    .frame(maxWidth: isLinking ? 132 : 250)
                    .animation(.easeInOut(duration: 0.35), value: isLinking)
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
    }

    // MARK: Linked

    @ViewBuilder private var linkedContent: some View {
        VStack(spacing: 12) {
            if model.reach == .offline {
                Text("\(model.reachNote ?? "NOCTIS isn’t answering.") NOCTIS needs to be on and connected to Wi-Fi.")
                    .noctis(.small, .secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if model.hasPendingChanges { PendingNote() }
            SmallPill(title: "Check again", busy: model.reach == .checking && model.isRefreshing) { model.refresh(force: true) }
        }
        .frame(maxWidth: .infinity)

        LabeledSection("Status") {
            Tile(padding: 0) {
                VStack(spacing: 0) {
                    RowItem(glyph: .voice, title: "Assistant", detail: assistantLine)
                    divider
                    RowItem(glyph: .calendar, title: "Google Calendar", detail: connLine(model.remote?.calendar))
                    divider
                    RowItem(glyph: .mail, title: "Gmail", detail: connLine(model.remote?.gmail))
                    divider
                    RowItem(glyph: .link, title: "Linked to this phone", detail: model.link.map { $0.linkedAt.formatted(date: .abbreviated, time: .omitted) } ?? "")
                }
            }
        }

        LabeledSection("On NOCTIS itself") {
            Tile(padding: 0) {
                VStack(spacing: 0) {
                    RowItem(glyph: .moon, title: "Alarms and sunrise", detail: "Swipe up on its face, or say “wake me at 6:30 on weekdays”.")
                    divider
                    RowItem(glyph: .voice, title: "Talk to it", detail: "Hold its face, double-tap it, or say “Hey Willow”.")
                    divider
                    RowItem(glyph: .wifi, title: "Wi-Fi", detail: "Swipe up on its face, then tap Wi-Fi. 2.4 GHz networks only.")
                }
            }
        }

        LabeledSection("Privacy") {
            VStack(spacing: 12) {
                Tile(padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(Self.promises.enumerated()), id: \.offset) { index, promise in
                            if index > 0 { divider }
                            RowItem(glyph: .shield, title: promise.title, detail: promise.detail)
                        }
                    }
                }
                SmallPill(title: "Read about privacy") { openURL(Legal.privacy) }
                    .frame(maxWidth: .infinity)
            }
        }

        PillButton(title: "Unlink NOCTIS", kind: .destructive, busy: model.isUnlinking) { confirmUnlink = true }
            .padding(.top, 4)
    }

    private var divider: some View { Hairline().padding(.leading, Metric.rowInset) }

    private var assistantLine: String {
        guard let remote = model.remote else { return "Unknown" }
        return remote.assistant ? "Ready to talk" : "Resting. It wakes when NOCTIS is online."
    }

    private func connLine(_ conn: Conn?) -> String {
        guard let conn else { return "Unknown" }
        return conn.linked ? (conn.account.isEmpty ? "Connected" : conn.account) : "Not connected"
    }

    private static let promises: [(title: String, detail: String)] = [
        ("This app never listens", "It doesn’t use your phone’s microphone, camera or location, and it has no analytics, ads or tracking."),
        ("Shared only when you agree", "What you set up here goes to NOCTIS’s online services after you say yes. You can take that back in your profile."),
        ("Nothing to scroll", "No feeds, no social apps and no notifications."),
        ("Estimates, labelled", "Sleep time and snoring are estimates from room sensing, never measurements."),
        ("Not a medical device", "NOCTIS doesn’t diagnose or treat any sleep condition."),
    ]
}
