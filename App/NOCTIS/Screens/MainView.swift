import SwiftUI
import NoctisCore

/// The app once it is set up: Tonight, Sleep and NOCTIS, the sheets that open over them, and the night screen that covers
/// everything while a night is tracked.
struct MainView: View {
    @Environment(AppModel.self) private var model
    @Environment(SleepSession.self) private var sleep
    @State private var tab: MainTab
    @State private var noctisPath: [MainTab]
    @State private var sheet: Sheet?

    private enum Sheet: String, Identifiable {
        case profile, people, place, consent
        var id: String { rawValue }
    }

    init(launch: LaunchState = .current) {
        _tab = State(initialValue: launch.tab.tab)
        _noctisPath = State(initialValue: launch.tab.tab == launch.tab ? [] : [launch.tab])
        _sheet = State(initialValue: launch.showsProfile ? .profile : launch.showsPeople ? .people
                       : launch.showsPlace ? .place : launch.showsConsent ? .consent : nil)
    }

    private var actions: NoctisActions {
        NoctisActions(
            profile: { sheet = .profile },
            people: { sheet = .people },
            place: { sheet = .place },
            tab: { choose($0) })
    }

    var body: some View {
        TabView(selection: $tab) {
            TonightTab()
                .tabItem { Label("Tonight", systemImage: "moon.stars") }
                .tag(MainTab.tonight)
            SleepTab()
                .tabItem { Label("Sleep", systemImage: "bed.double") }
                .tag(MainTab.sleep)
            DeviceTab(path: $noctisPath)
                .tabItem { Label { Text("NOCTIS") } icon: { Image(uiImage: GlyphImage.template(.device)) } }
                .tag(MainTab.device)
        }
        .tint(Ink.accent)
        .environment(\.noctisActions, actions)
        .onChange(of: tab) { _, _ in Haptics.selection() }
        .sheet(item: $sheet) { which in
            switch which {
            case .profile: ProfileSheet()
            case .people: PeopleSheet(initial: model.local.contacts)
            case .place: PlaceSheet()
            case .consent: ShareConsentSheet(mode: .ask)
            }
        }
        .fullScreenCover(isPresented: nightShowing) {
            SleepModeView()
                .environment(\.noctisActions, actions)
        }
    }

    private var nightShowing: Binding<Bool> {
        Binding(get: { sleep.state != .idle }, set: { showing in if !showing { sleep.closeMorning() } })
    }

    private func choose(_ next: MainTab) {
        let target = next.tab
        if target != tab { withAnimation(.easeInOut(duration: 0.25)) { tab = target } }
        if target == .device { noctisPath = next == target ? [] : [next] }
    }
}
