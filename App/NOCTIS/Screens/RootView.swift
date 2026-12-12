import SwiftUI
import NoctisCore

/// Decides which part of the app to show: welcome, first-time setup, or the app itself.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.preview) private var preview

    var body: some View {
        ZStack {
            Ink.night.ignoresSafeArea()
            if model.loaded { content }
        }
        .animation(.easeInOut(duration: 0.45), value: model.gate)
        .animation(.easeInOut(duration: 0.3), value: model.loaded)
        .safeAreaInset(edge: .top, spacing: 0) { banner }
        .toasts()
        .task { model.start() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.appBecameActive() }
        }
        #if DEBUG
        .environment(\.noctisNow, pinnedClock)
        #endif
    }

    @ViewBuilder private var content: some View {
        #if DEBUG
        if LaunchState.current.showsDesign {
            DesignGallery()
        } else {
            gate
        }
        #else
        gate
        #endif
    }

    @ViewBuilder private var gate: some View {
        switch model.gate {
        case .welcome: WelcomeView().transition(.opacity)
        case .setup: SetupView().transition(.opacity)
        case .main: MainView().transition(.opacity)
        }
    }

    /// Said on every screen while sample data is showing, so it can't be mistaken for the real thing.
    @ViewBuilder private var banner: some View {
        if preview.isOn {
            PreviewBanner()
        } else {
            #if DEBUG
            if Demo.scenario != nil && !Demo.hidesBanner { DemoBanner() }
            #endif
        }
    }

    #if DEBUG
    /// The demo keeps the clock still, so the screens read the same on every run.
    private var pinnedClock: @Sendable (Date) -> Date {
        guard Demo.scenario != nil else { return { $0 } }
        let fixed = Demo.clock
        return { _ in fixed }
    }
    #endif
}
