import GoogleSignIn
import NoctisCore
import SwiftUI

@main
struct NoctisApp: App {
    @State private var model: AppModel
    private let connectivity = Connectivity()

    init() {
        Appearance.apply()
        #if DEBUG
        if let scenario = Demo.scenario {
            _model = State(initialValue: Demo.makeModel(scenario))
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

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(.dark)
                .tint(Ink.amber)
                .onOpenURL { url in GIDSignIn.sharedInstance.handle(url) }
                .task {
                    connectivity.start { [model] online in model.connectionChanged(online: online) }
                }
        }
    }
}
