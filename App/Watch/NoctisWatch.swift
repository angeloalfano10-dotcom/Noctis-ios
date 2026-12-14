import SwiftUI
import WatchConnectivity
import WatchKit

@main
struct NoctisWatch: App {
    @WKApplicationDelegateAdaptor(WakeDelegate.self) private var wake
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
                        if let activity = link.summary.activity, let seen = link.summary.contact {
                            TimelineView(.everyMinute) { tick in
                                Text(tick.date.timeIntervalSince(seen)<110 ? activity : "Refresh device status").font(.caption2)
                            }
                        }
                        if let plan = link.summary.windDown, link.summary.started == nil {
                            Text("Wind down \(plan,style:.time)").font(.caption)
                        }
                        if wake.armed != nil {
                            Button("Cancel wrist wake") { wake.cancel() }
                        } else if let date = link.summary.alarm, !link.summary.offline {
                            Button("Wake with taps") { wake.schedule(date) }
                        }
                        Text(wake.note).font(.caption2)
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
                .onChange(of:link.summary) {
                    if let date = wake.armed, date != link.summary.alarm { wake.cancel() }
                }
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

@MainActor
final class WakeDelegate: NSObject, WKApplicationDelegate, ObservableObject, WKExtendedRuntimeSessionDelegate {
    @Published var note = "Wrist taps are optional. Keep the bedside alarm on."
    @Published var armed: Date? = UserDefaults.standard.object(forKey:"wristWake") as? Date
    private var current: WKExtendedRuntimeSession?

    func schedule(_ date: Date) {
        guard (60...129600).contains(date.timeIntervalSinceNow) else {
            note = "Choose a wake time between one minute and 36 hours away."
            return
        }
        let session = WKExtendedRuntimeSession()
        current = session
        session.delegate = self
        armed = date
        UserDefaults.standard.set(date,forKey:"wristWake")
        note = "Taps requested for " + date.formatted(date:.omitted,time:.shortened)
        session.start(at:date)
    }
    func cancel() {
        current?.invalidate()
        clear("Wrist wake cancelled. Bedside alarm unchanged.")
    }
    private func clear(_ message:String) {
        current = nil; armed = nil
        UserDefaults.standard.removeObject(forKey:"wristWake")
        note = message
    }
    nonisolated func handle(_ session: WKExtendedRuntimeSession) {
        Task { @MainActor in
            self.current = session
            session.delegate = self
            if session.state == .running { self.alert(session) }
        }
    }
    private func alert(_ session:WKExtendedRuntimeSession) {
        guard session === current, let armed, abs(armed.timeIntervalSinceNow)<600 else { session.invalidate(); return }
        session.notifyUser(hapticType:.notification,repeatHandler:nil)
        note = "Good morning"
    }
    nonisolated func extendedRuntimeSessionDidStart(_ session: WKExtendedRuntimeSession) {
        Task { @MainActor in self.alert(session) }
    }
    nonisolated func extendedRuntimeSessionWillExpire(_ session: WKExtendedRuntimeSession) {}
    nonisolated func extendedRuntimeSession(_ session: WKExtendedRuntimeSession,
        didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason, error: Error?) {
        let message = error == nil ? "Wrist wake ended." : "Taps unavailable. Check your bedside alarm."
        Task { @MainActor in if self.current === session { self.clear(message) } }
    }
}
