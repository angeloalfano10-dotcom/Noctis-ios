import SwiftUI
import NoctisCore

/// Sign in or create an account with an email and a password.
struct EmailSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private enum Tag: Hashable { case name, email, password }

    @State private var mode = 0                      // 0 sign in, 1 create account
    @State private var name = ""
    @State private var email = ""
    @State private var password = ""
    @State private var busy = false
    @State private var sendingReset = false
    @State private var notice: (text: String, kind: Notice.Kind)?
    @FocusState private var focus: Tag?

    private var creating: Bool { mode == 1 }

    var body: some View {
        ZStack {
            Ink.night.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    HStack(alignment: .top) {
                        if creating {
                            SunHeadline(before: "Create your", sun: "account.")
                        } else {
                            SunHeadline(before: "Sign in with", sun: "email.")
                        }
                        Spacer(minLength: 12)
                        CloseButton { dismiss() }
                    }
                    Segmented(items: ["Sign in", "Create account"], selection: $mode)
                    VStack(spacing: 16) {
                        if creating {
                            NoctisField(title: "First name", text: $name, tag: Tag.name, focus: $focus, prompt: "What NOCTIS calls you",
                                        contentType: .name, capitalization: .words)
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                        NoctisField(title: "Email", text: $email, tag: Tag.email, focus: $focus, prompt: "you@example.com",
                                    keyboard: .emailAddress, contentType: .emailAddress)
                        NoctisField(title: "Password", text: $password, tag: Tag.password, focus: $focus,
                                    prompt: creating ? "At least 8 characters" : "Your password", secure: true,
                                    contentType: creating ? .newPassword : .password, submitLabel: .go, onSubmit: submit)
                    }
                    if let notice { Notice(text: notice.text, kind: notice.kind) }
                    if !creating {
                        PillButton(title: "Forgot your password?", kind: .quiet, busy: sendingReset, fills: false) { sendReset() }
                    } else {
                        Text("We’ll send a link to confirm your email. Your account only identifies you: your settings stay on this phone and your NOCTIS.")
                            .noctis(.small, .muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, Metric.margin)
                .padding(.top, 28)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollBounceBehavior(.basedOnSize)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            PillButton(title: creating ? "Create account" : "Sign in", busy: busy) { submit() }
                .padding(.horizontal, Metric.margin)
                .padding(.vertical, 12)
                .background(Ink.night.overlay(alignment: .top) { Hairline() })
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: mode)
        .onChange(of: mode) { _, _ in notice = nil }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationBackground(Ink.night)
        .preferredColorScheme(.dark)
    }

    private func submit() {
        guard !busy else { return }
        let address = email.trimmingCharacters(in: .whitespacesAndNewlines)
        if creating && name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return fail("Add your first name, so NOCTIS knows what to call you.", .name) }
        if !Contact.isValidEmail(address) { return fail(AccountError.invalidEmail.message, .email) }
        if password.isEmpty { return fail("Enter your password.", .password) }
        if creating && password.count < 8 { return fail(AccountError.weakPassword.message, .password) }
        busy = true
        notice = nil
        focus = nil
        Task {
            defer { busy = false }
            do {
                if creating {
                    try await model.createAccount(name: name, email: address, password: password)
                    model.say("Confirmation email sent")
                } else {
                    try await model.signIn(email: address, password: password)
                }
                dismiss()
            } catch let error as AccountError {
                guard error != .cancelled else { return }
                notice = (error.message, error == .notConfigured ? .info : .error)
            } catch {
                notice = (AccountError.failed("").message, .error)
            }
        }
    }

    private func fail(_ text: String, _ field: Tag) {
        notice = (text, .error)
        focus = field
        Haptics.warning()
    }

    private func sendReset() {
        let address = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard Contact.isValidEmail(address) else { return fail("Type your email above first.", .email) }
        guard !sendingReset else { return }
        sendingReset = true
        notice = nil
        Task {
            defer { sendingReset = false }
            do {
                try await model.account.sendPasswordReset(email: address)
                notice = ("If there’s an account for \(address), a reset link is on its way.", .info)
            } catch let error as AccountError {
                guard error != .cancelled else { return }
                notice = (error.message, error == .notConfigured ? .info : .error)
            } catch {
                notice = (AccountError.failed("").message, .error)
            }
        }
    }
}

/// The round close button at the corner of a sheet.
struct CloseButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Glyph(name: .close, size: 20, color: Ink.cream)
                .frame(width: 44, height: 44)
                .background { Circle().fill(Ink.night); Circle().fill(Ink.control) }
                .overlay(Circle().strokeBorder(Ink.hair, lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Close")
    }
}
