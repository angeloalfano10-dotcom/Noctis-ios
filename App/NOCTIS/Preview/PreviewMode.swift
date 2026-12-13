import SwiftUI
import NoctisCore

/// A way to look around the whole app without a NOCTIS: invented people, plans and a forecast, every screen working. Nothing in
/// it is sent anywhere or saved, and a banner says so on every screen. It is for anyone who wants to see what the app does
/// before the device is in their hands, and for whoever reviews the app without one.
enum PreviewMode {
    /// A model already linked to a sample NOCTIS, with everything connected.
    @MainActor
    static func makeModel(now: @escaping @Sendable () -> Date = { Date() }) -> AppModel {
        let start = now()
        var local = LocalData()
        local.guest = true
        local.onboarded = true
        local.sharingAllowedAt = start
        local.ai = Sample.settings
        local.contacts = Sample.people
        local.place = Sample.place
        return AppModel(
            account: SampleAccount(person: nil),
            store: SampleStore(local),
            secrets: SampleSecrets(link: Sample.link(now: start)),
            weather: SampleWeather(),
            bridges: SampleBridges(mode: .online(connected: true), now: start, anyCode: true),
            appleSignInEnabled: false,
            now: now)
    }
}

/// What the screens can do about the preview: see whether it is on, start it, leave it.
struct PreviewControl {
    var isOn = false
    var start: @MainActor () -> Void = {}
    var leave: @MainActor () -> Void = {}
}

private struct PreviewKey: EnvironmentKey {
    static let defaultValue = PreviewControl()
}

extension EnvironmentValues {
    var preview: PreviewControl {
        get { self[PreviewKey.self] }
        set { self[PreviewKey.self] = newValue }
    }
}

/// The pill that says "this is not real" on every screen while the preview is on: above the tab bar on the tabs, under the
/// status bar on the screens before them.
struct PreviewBanner: View {
    @Environment(\.preview) private var preview

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(Ink.accent).frame(width: 8, height: 8).accessibilityHidden(true)
            Text("Preview, sample data").noctis(.small, .primary)
            Spacer(minLength: 8)
            Button { preview.leave() } label: {
                Text("Leave").noctis(.eyebrow, .accent)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .contentShape(Capsule())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Leave preview")
        }
        .padding(.leading, 18)
        .padding(.trailing, 4)
        .frame(minHeight: 46)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Ink.separator, lineWidth: 0.5))
        .padding(.horizontal, Metric.margin)
        .padding(.vertical, 6)
        .accessibilityElement(children: .contain)
    }
}

/// Whichever pill says "this is not real": the preview's, or in a debug build the demo's. The pages of a tab carry it themselves,
/// above the tab bar, because a TabView's pages don't make room for a strip placed around the TabView. Every other screen
/// gets it from the root.
struct SampleBanner: View {
    @Environment(\.preview) private var preview

    var body: some View {
        #if DEBUG
        if preview.isOn {
            PreviewBanner()
        } else if Demo.scenario != nil && !Demo.hidesBanner {
            DemoBanner()
        }
        #else
        if preview.isOn { PreviewBanner() }
        #endif
    }
}

/// Where a screen with no NOCTIS to show offers the preview.
struct LookAround: View {
    @Environment(\.preview) private var preview

    var body: some View {
        if !preview.isOn {
            VStack(alignment: .leading, spacing: 10) {
                Text("No NOCTIS with you?").noctis(.small, .secondary)
                SmallPill(title: "Look around with sample data") { preview.start() }
                    .accessibilityHint("Opens the app with invented people and plans. Nothing is sent or saved.")
            }
            .padding(.top, 4)
        }
    }
}
