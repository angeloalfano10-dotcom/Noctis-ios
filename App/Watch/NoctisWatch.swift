import SwiftUI
import WatchConnectivity

@main
struct NoctisWatch: App {
    @StateObject private var link = WatchLink()
    var body: some Scene {
        WindowGroup {
            ScrollView {
                VStack(spacing: 10) {
                    Image(systemName: "moon.stars.fill").foregroundStyle(.orange)
                    if link.summary.enabled {
                        TimelineView(.everyMinute) { tick in
                            Text(link.summary.alarmLabel(at: tick.date))
                                .font(.title3.bold()).monospacedDigit()
                        }
                        if let checked = link.summary.checked {
                            Text("Checked \(checked, style: .relative) ago").font(.caption2)
                        }
                        if link.summary.offline { Text("Offline · last known alarm").foregroundStyle(.orange) }
                        if let start = link.summary.started {
                            Text("Tracking since \(start, style: .time)")
                        } else {
                            Button("Start sleep") { link.request("start") }.tint(.orange)
                        }
                        if let mins = link.summary.sleepMinutes, let date = link.summary.wakeDate {
                            Text("\(date, format: .dateTime.month().day()) · \(mins / 60)h \(mins % 60)m asleep")
                                .font(.caption)
                        }
                    } else { Text("Enable Apple Watch in the NOCTIS tab on iPhone.") }
                    Button("Refresh") { link.request("refresh") }
                    Text(link.status).font(.caption2).foregroundStyle(.secondary)
                }.multilineTextAlignment(.center)
            }
        }
    }
}

@MainActor
final class WatchLink: NSObject, ObservableObject, WCSessionDelegate {
    @Published var summary = BedsideSnapshot()
    @Published var status = ""
    override init() {
        super.init()
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func request(_ command: String) {
        guard WCSession.default.isReachable else { status = "Open NOCTIS on iPhone."; return }
        WCSession.default.sendMessage(["command": command], replyHandler: { reply in
            let message = reply["status"] as? String ?? ""
            Task { @MainActor in self.status = message }
        }, errorHandler: { _ in
            Task { @MainActor in self.status = "Couldn’t reach iPhone." }
        })
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        if state == .activated { receive(session.receivedApplicationContext) }
    }
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        let text = message["status"] as? String ?? ""
        Task { @MainActor in self.status = text }
    }
    nonisolated func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
        receive(context)
    }
    nonisolated private func receive(_ context: [String: Any]) {
        let summary = BedsideSnapshot.decode(context[BedsideSnapshot.key] as? Data)
        Task { @MainActor in self.summary = summary; self.status = "" }
    }
}
