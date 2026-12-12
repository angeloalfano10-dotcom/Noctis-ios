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

/// The strip across the top of every screen while the preview is on.
struct PreviewBanner: View {
    @Environment(\.preview) private var preview

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(Ink.amber).frame(width: 8, height: 8).accessibilityHidden(true)
            Text("Preview, sample data").noctis(.small, .amber)
            Spacer(minLength: 8)
            Button { preview.leave() } label: {
                Text("Leave").noctis(.label)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    .contentShape(Capsule())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Leave preview")
        }
        .padding(.leading, Metric.margin)
        .padding(.trailing, Metric.margin - 8)
        .frame(minHeight: 44)
        .background(Ink.night.ignoresSafeArea(edges: .top))
        .overlay(alignment: .bottom) { Hairline() }
        .accessibilityElement(children: .contain)
    }
}

/// Whichever strip says "this is not real": the preview's, or in a debug build the demo's. The pages of a tab carry it inside their
/// own pinned header, because a TabView's pages don't make room for a strip placed around the TabView (it covered the avatar
/// and so the way to the profile). Every other screen gets it from the root.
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
                Text("No NOCTIS with you?").noctis(.small, .muted)
                SmallPill(title: "Look around with sample data") { preview.start() }
                    .accessibilityHint("Opens the app with invented people and plans. Nothing is sent or saved.")
            }
            .padding(.top, 4)
        }
    }
}
