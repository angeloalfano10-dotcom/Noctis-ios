import GoogleSignIn
import NoctisCore
import SwiftUI

@main
struct NoctisApp: App {
    @State private var model: AppModel
    /// The sample app, while someone is looking around. The real one waits underneath, untouched.
    @State private var sample: AppModel?
    private let connectivity = Connectivity()

    init() {
        Appearance.apply()
        #if DEBUG
        if let scenario = Demo.scenario {
            _model = State(initialValue: Demo.makeModel(scenario))
            if scenario == .preview {
                let fixed = Demo.clock
                _sample = State(initialValue: PreviewMode.makeModel(now: { fixed }))
            }
            return
        }
        #endif
        let appleEnabled = (Bundle.main.object(forInfoDictionaryKey: "NoctisSignInWithApple") as? String) == "YES"
        _model = State(initialValue: AppModel(
            account: FirebaseAccountService(appleEnabled: appleEnabled),
            store: FileLocalStore(),
            secrets: KeychainSecretStore(),
            weather: OpenMeteo(),
            bridges: RelayBridgeProvider(),
            appleSignInEnabled: appleEnabled))
    }

    private var preview: PreviewControl {
        PreviewControl(
            isOn: sample != nil,
            start: { sample = PreviewMode.makeModel() },
            leave: { sample = nil })
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .id(sample == nil ? "app" : "preview")        // each starts afresh: its own screens, its own sheets
                .environment(sample ?? model)
                .environment(\.preview, preview)
                .preferredColorScheme(.dark)
                .tint(Ink.amber)
                .onOpenURL { url in GIDSignIn.sharedInstance.handle(url) }
                .task {
                    connectivity.start { [model] online in model.connectionChanged(online: online) }
                }
        }
    }
}
