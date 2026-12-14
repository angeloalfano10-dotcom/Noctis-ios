import SwiftUI
import NoctisCore

/// The app once it is set up: Tonight, Sleep and NOCTIS, the sheets that open over them, and the night screen that covers
/// everything while a night is tracked.
struct MainView: View {
    @Environment(AppModel.self) private var model
    @Environment(SleepSession.self) private var sleep
    @Environment(\.preview) private var preview
    @State private var sleepRoot = UUID()
    @State private var alarmsOpen = false
    @State private var minimized = false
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
            resume: { minimized = false },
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
            SleepTab().id(sleepRoot)
                .tabItem { Label("Sleep", systemImage: "bed.double") }
                .tag(MainTab.sleep)
            DeviceTab(path: $noctisPath)
                .tabItem { Label { Text("NOCTIS") } icon: { Image(uiImage: GlyphImage.template(.device)) } }
                .tag(MainTab.device)
        }
        .tint(Ink.accent)
        .environment(\.noctisActions, actions)
        .onChange(of: tab) { _, _ in Haptics.selection() }
        .onChange(of: BedsideRoute.shared.requested, initial: true) {
            guard let route = BedsideRoute.shared.requested else { return }
            BedsideRoute.shared.requested = nil
            guard !preview.isOn, model.linked else { choose(.device); return }
            switch route {
            case .alarms:
                choose(.device)
                alarmsOpen = true
            case .sleep:
                choose(.tonight)
                minimized = false
                Task {
                    if !sleep.canStart {
                        await model.refreshAndWait()
                    }
                    if sleep.canStart { await sleep.start() }
                    else { model.say("Check your connection to NOCTIS.") }
                }
            }
        }
        .sheet(isPresented: $alarmsOpen) {
            NavigationStack {
                ScrollView { AlarmsSection().padding() }
                    .navigationTitle("Alarms")
                    .toolbar { Button("Done") { alarmsOpen = false } }
            }
        }
        .sheet(item: $sheet) { which in
            switch which {
            case .profile: ProfileSheet()
            case .people: PeopleSheet(initial: model.local.contacts)
            case .place: PlaceSheet()
            case .consent: ShareConsentSheet(mode: .ask)
            }
        }
        .onChange(of: sleep.state) { minimized = false }
        .safeAreaInset(edge: .bottom) {
            if minimized && sleep.state == .tracking && tab != .tonight {
                Button("Sleep tracking · Return to night") { minimized = false }
                    .frame(maxWidth: .infinity, minHeight: 44).background(.bar)
            }
        }
        .fullScreenCover(isPresented: nightShowing) {
            SleepModeView(minimize: { minimized = true })
                .environment(\.noctisActions, actions)
        }
    }

    private var nightShowing: Binding<Bool> {
        Binding(get: { sleep.state == .morning || (sleep.state == .tracking && !minimized) }, set: { _ in })
    }

    private func choose(_ next: MainTab) {
        let target = next.tab
        if target == .sleep { sleepRoot = UUID() }
        if target != tab { withAnimation(Pace.page) { tab = target } }
        if target == .device { noctisPath = next == target ? [] : [next] }
    }
}
