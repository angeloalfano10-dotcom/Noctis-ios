import AppIntents
import Foundation
import Observation

@MainActor @Observable
final class BedsideRoute {
    static let shared = BedsideRoute()
    enum Destination { case sleep, alarms }
    var requested: Destination?
}

struct StartNightIntent: AppIntent {
    static var title: LocalizedStringResource = "Start sleep on NOCTIS"
    static var openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult {
        BedsideRoute.shared.requested = .sleep
        return .result()
    }
}

struct ManageAlarmsIntent: AppIntent {
    static var title: LocalizedStringResource = "Manage NOCTIS alarms"
    static var openAppWhenRun = true
    @MainActor func perform() async throws -> some IntentResult {
        BedsideRoute.shared.requested = .alarms
        return .result()
    }
}

struct NoctisShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: StartNightIntent(), phrases: ["Start sleep with \(.applicationName)"],
                    shortTitle: "Start sleep", systemImageName: "moon.fill")
        AppShortcut(intent: ManageAlarmsIntent(), phrases: ["Manage my \(.applicationName) alarms"],
                    shortTitle: "Manage alarms", systemImageName: "alarm")
    }
}
