import SwiftUI
import NoctisCore

/// The app once it is set up: four tabs, and the sheets that open over them.
struct MainView: View {
    @Environment(AppModel.self) private var model
    @State private var tab: MainTab
    @State private var sheet: Sheet?

    private enum Sheet: String, Identifiable {
        case profile, people, place, consent
        var id: String { rawValue }
    }

    init(launch: LaunchState = .current) {
        _tab = State(initialValue: launch.tab)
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
                .tabItem { Label { Text("Tonight") } icon: { Image(uiImage: GlyphImage.template(.moon)) } }
                .tag(MainTab.tonight)
            AssistantTab()
                .tabItem { Label { Text("Assistant") } icon: { Image(uiImage: GlyphImage.template(.voice)) } }
                .tag(MainTab.assistant)
            ConnectionsTab()
                .tabItem { Label { Text("Connections") } icon: { Image(uiImage: GlyphImage.template(.link)) } }
                .tag(MainTab.connections)
            DeviceTab()
                .tabItem { Label { Text("NOCTIS") } icon: { Image(uiImage: GlyphImage.template(.device)) } }
                .tag(MainTab.device)
        }
        .tint(Ink.amber)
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
    }

    private func choose(_ next: MainTab) {
        guard next != tab else { return }
        withAnimation(.easeInOut(duration: 0.25)) { tab = next }
    }
}
