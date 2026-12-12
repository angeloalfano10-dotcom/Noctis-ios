import Foundation
import Network

/// Watches whether this phone has a connection, so the app can try NOCTIS again the moment it comes back.
final class Connectivity: @unchecked Sendable {
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "tech.offhours.noctis.connectivity")

    func start(_ change: @escaping @MainActor @Sendable (Bool) -> Void) {
        monitor.pathUpdateHandler = { path in
            let online = path.status == .satisfied
            Task { @MainActor in change(online) }
        }
        monitor.start(queue: queue)
    }

    deinit { monitor.cancel() }
}
