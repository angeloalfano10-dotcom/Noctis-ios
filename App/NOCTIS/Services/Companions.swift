import ActivityKit
import NoctisCore
import SwiftUI
import WatchConnectivity
import WidgetKit

/// Publish from the real account only. The preview never writes shared state.
struct CompanionSync: ViewModifier {
    let model: AppModel
    let sleep: SleepSession
    @AppStorage("shareWatch") private var watch = false
    @AppStorage("showLiveNight") private var live = false
    @Environment(\.scenePhase) private var phase

    private var state: BedsideSnapshot {
        guard model.loaded, model.linked, model.gate == .main else { return BedsideSnapshot() }
        let last = sleep.book.latest
        let confirmed = model.remote?.bedside == true ? model.alarmsConfirmedAt : nil
        return BedsideSnapshot(alarm: confirmed == nil ? nil : sleep.nextAlarm?.at, checked: confirmed,
                               started: sleep.state == .tracking ? sleep.started : nil,
                               sleepMinutes: last.flatMap { $0.hasSleep ? Int(($0.asleep / 60).rounded()) : nil },
                               wakeDate: last?.end, offline: model.reach == .offline || model.remote?.boardOffline == true,
                               enabled: true, activity:model.phase?.label,
                               windDown:confirmed == nil ? nil : sleep.nextAlarm.map {
                                   model.local.ritual.bedtime(for:$0.at.addingTimeInterval(-Double($0.alarm.window)*60),history:sleep.book.nights).date
                               },contact:model.lastPulse)
    }

    func body(content: Content) -> some View {
        content
            .task(id:phase == .active && model.linked && model.remote?.hardware != nil && model.gate == .main) {
                guard phase == .active, model.linked, model.remote?.hardware != nil, model.gate == .main else { return }
                while !Task.isCancelled {
                    await model.pollStatus()
                    if let current = model.phase, (current == .tracking) != sleep.isTracking && !model.isSavingAlarms {
                        if await model.inspect() { sleep.receiveBoardNight(model.remote) }
                    }
                    do { try await Task.sleep(for:.seconds(12)) } catch { return }
                }
            }
            .onChange(of:sleep.state) {
                if sleep.isTracking, model.linked, let start = sleep.started, abs(start.timeIntervalSinceNow)<60 {
                    RitualAudio.shared.begin(model.local.ritual)
                } else { RitualAudio.shared.stop() }
            }
            .onChange(of: model.loaded) { publish() }
            .onChange(of: state, initial: true) { publish() }
            .onChange(of: watch) { publish() }
            .onChange(of: live) { publish() }
            .onChange(of: phase) { if phase == .active { publish() } }
    }

    private func publish() {
        #if DEBUG
        guard Demo.scenario == nil else { return }
        #endif
        guard model.loaded else { return }
        if !model.linked {
            if watch { watch = false }
            if live { live = false }
        }
        let snapshot = state
        // Don't erase a confirmed alarm while the first check after launch is in flight.
        if snapshot.enabled && model.remote == nil && model.reach == .checking { return }
        PhoneWatch.shared.send(watch ? snapshot : BedsideSnapshot(), model: model, sleep: sleep)
        var widget = snapshot
        widget.activity = nil
        widget.windDown = nil
        widget.contact = nil
        widget.sleepMinutes = nil
        widget.wakeDate = nil
        if let defaults = UserDefaults(suiteName: BedsideSnapshot.group),
           let data = try? JSONEncoder().encode(widget), BedsideSnapshot.decode(defaults.data(forKey: BedsideSnapshot.key)) != widget {
            defaults.set(data, forKey: BedsideSnapshot.key)
            WidgetCenter.shared.reloadTimelines(ofKind: "NoctisAlarm")
        }
        let start = live ? snapshot.started : nil
        for activity in Activity<NightActivity>.activities {
            if activity.attributes.started != start {
                Task { await activity.end(nil, dismissalPolicy: .immediate) }
            }
        }
        guard let start, ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let content = ActivityContent(state: NightActivity.ContentState(alarm: snapshot.alarm),
                                      staleDate: start.addingTimeInterval(8 * 3600))
        if let current = Activity<NightActivity>.activities.first(where: { $0.attributes.started == start }) {
            Task { await current.update(content) }
        } else if phase == .active && Date().timeIntervalSince(start) < 8 * 3600 {
            _ = try? Activity.request(attributes: NightActivity(started: start), content: content, pushType: nil)
        }
    }
}

@MainActor
final class PhoneWatch: NSObject, WCSessionDelegate {
    static let shared = PhoneWatch()
    private var summary = BedsideSnapshot()
    private weak var model: AppModel?
    private weak var sleep: SleepSession?

    func send(_ state: BedsideSnapshot, model: AppModel, sleep: SleepSession) {
        guard WCSession.isSupported() else { return }
        self.model = model
        self.sleep = sleep
        summary = state
        let session = WCSession.default
        if session.activationState != .activated {
            session.delegate = self
            session.activate()
        } else { transfer() }
    }

    private func transfer() {
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled,
              let data = try? JSONEncoder().encode(summary) else { return }
        try? session.updateApplicationContext([BedsideSnapshot.key: data])
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        if state == .activated { Task { @MainActor in self.transfer() } }
    }
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) { Task { @MainActor in self.transfer() } }
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any],
                             replyHandler: @escaping ([String: Any]) -> Void) {
        let command = message["command"] as? String
        Task { @MainActor in
            guard self.summary.enabled, UserDefaults.standard.bool(forKey: "shareWatch"),
                  let model = self.model, model.linked, let sleep = self.sleep else {
                replyHandler(["status": "Enable Watch in NOCTIS on iPhone."])
                return
            }
            if command == "start", sleep.canStart, sleep.state == .idle, !sleep.syncing {
                replyHandler(["status": "Request sent. Check tracking status."])
                await sleep.start()
                guard self.summary.enabled, model.linked else { return }
                if sleep.state == .tracking { self.summary.started = sleep.started }
                self.transfer()
                if sleep.syncError != nil, WCSession.default.isReachable {
                    WCSession.default.sendMessage(["status": "Start not confirmed. Check NOCTIS."], replyHandler: nil, errorHandler: nil)
                }
            } else {
                model.refresh(force: true)
                self.transfer()
                replyHandler(["status": command == "refresh" ? "Refresh requested" : "Check NOCTIS on iPhone"])
            }
        }
    }
}
