import SwiftUI
import NoctisCore

/// Who receives what, kept in one place so every screen says the same thing and the words stay true when a service
/// changes. Anything that names another company is here.
enum Disclosure {
    /// The online voice and chat service NOCTIS's answers come from.
    static let assistantService = "xiaozhi.me"
    /// The service that holds NOCTIS's connection to Google.
    static let googleService = "Composio"
}

/// What is shared, with whom, and how to stop it. Shown the first time the owner links NOCTIS, because linking is the
/// moment this phone starts sending. Opened again from the profile to read it, and to turn sharing off.
struct ShareConsentSheet: View {
    enum Mode { case ask, review }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    let mode: Mode
    /// Called once the owner has agreed, after this sheet closes.
    var onAgree: () -> Void = {}

    @State private var confirmOff = false

    private var allowed: Bool { model.sharingAllowed }

    private var detail: String {
        switch mode {
        case .ask: return "Nothing is sent to NOCTIS until you agree. This is what goes where."
        case .review:
            guard allowed else { return "Sharing is off. This phone sends NOCTIS nothing." }
            if let when = model.local.sharingAllowedAt {
                return "You agreed on \(when.formatted(date: .abbreviated, time: .omitted)). This is what goes where."
            }
            return "This is what goes where."
        }
    }

    var body: some View {
        SheetPage(title: mode == .ask ? "Before you link" : "Sharing", detail: detail, onClose: { dismiss() }) {
            VStack(alignment: .leading, spacing: 26) {
                LabeledSection("What is shared") {
                    Tile(padding: 0) {
                        VStack(spacing: 0) {
                            RowItem(glyph: .person, title: "About you",
                                    detail: "What NOCTIS should call you, how it speaks, and anything you tell it about yourself.")
                            divider
                            RowItem(glyph: .mail, title: "Your account",
                                    detail: "Your name and email address, if you signed in. Nothing if you use the app without an account.")
                            divider
                            RowItem(glyph: .people, title: "People",
                                    detail: "Names and email addresses of the people NOCTIS may write to for you.")
                            divider
                            RowItem(glyph: .calendar, title: "Calendar and email",
                                    detail: "Only if you connect Google. NOCTIS reads event titles and times, and sends notes you have approved. It doesn’t read your inbox.")
                            divider
                            RowItem(glyph: .moon, title: "Alarms and sleep estimates",
                                    detail: "Alarms sync both ways. NOCTIS sends room levels and activity counts through the bridge. Sleep audio stays on the device and is discarded.")
                        }
                    }
                }
                LabeledSection("Who receives it") {
                    Tile(padding: 0) {
                        VStack(spacing: 0) {
                            RowItem(glyph: .device, title: "Your NOCTIS and its online service",
                                    detail: "Sealed on this phone and sent through a relay that can’t read it. Your bridge opens it to sync with NOCTIS.")
                            divider
                            RowItem(glyph: .voice, title: Disclosure.assistantService,
                                    detail: "NOCTIS talks through an online voice and chat service run by another company. Parts of what you share are passed to it so NOCTIS can answer as you asked. Its answers are written by an AI service.")
                            divider
                            RowItem(glyph: .link, title: Disclosure.googleService,
                                    detail: "Holds NOCTIS’s connection to Google, if you make one. Google asks you first, and you can disconnect any time.")
                        }
                    }
                }
                LabeledSection("Your say") {
                    Tile(padding: 0) {
                        VStack(spacing: 0) {
                            RowItem(glyph: .shield, title: "Take it back any time",
                                    detail: "Turn sharing off in your profile. NOCTIS is asked to forget what you told it, and this phone is unlinked.")
                            divider
                            Button { openURL(Legal.privacy) } label: {
                                RowItem(glyph: .info, title: "Privacy notice", detail: "offhours.tech/privacy") { Chevron() }
                            }
                            .buttonStyle(RowPressStyle())
                        }
                    }
                }
            }
        } bar: {
            bar
        }
        .confirmationDialog("Turn off sharing?", isPresented: $confirmOff, titleVisibility: .visible) {
            Button("Turn off and unlink", role: .destructive) {
                Task {
                    await model.withdrawSharing()
                    dismiss()
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("NOCTIS is asked to forget your name, what you told it and the people you added. This phone is unlinked, and you’ll need a new code to link it again. If NOCTIS can’t be reached, it keeps them until you contact us.")
        }
    }

    @ViewBuilder private var bar: some View {
        switch mode {
        case .ask:
            SheetBar {
                PillButton(title: "Agree and continue") {
                    model.allowSharing()
                    dismiss()
                    onAgree()
                }
                PillButton(title: "Not now", kind: .quiet) { dismiss() }
            }
        case .review:
            if allowed {
                SheetBar {
                    PillButton(title: "Turn off sharing", kind: .destructive, busy: model.isUnlinking) { confirmOff = true }
                }
            }
        }
    }

    private var divider: some View { Hairline().padding(.leading, Metric.rowInset) }
}
