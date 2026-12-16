import SwiftUI
import NoctisCore

/// The app once it is set up: Tonight, Sleep and NOCTIS, the sheets that open over them, and the night screen that covers
/// everything while a night is tracked.
struct MainView: View {
    @Environment(AppModel.self) private var model
    @Environment(SleepSession.self) private var sleep
    @State private var tab: MainTab
    @State private var noctisPath: [MainTab]
    @State private var sheet: Sheet?

    private enum Sheet: Identifiable {
        case profile, people, place, consent
        case alarmEditor(DeviceAlarm, isNew: Bool, conflictMessage: String?)
        case wake(DeviceAlarm, isNew: Bool)

        var id: String {
            switch self {
            case .profile: return "profile"
            case .people: return "people"
            case .place: return "place"
            case .consent: return "consent"
            case .alarmEditor(let alarm, _, _): return "alarm-\(alarm.id)"
            case .wake(let alarm, _): return "wake-\(alarm.id)"
            }
        }
    }

    init(launch: LaunchState = .current) {
        _tab = State(initialValue: launch.tab.tab)
        _noctisPath = State(initialValue: launch.tab.tab == launch.tab ? [] : [launch.tab])
        let initialSheet: Sheet?
        if launch.showsProfile {
            initialSheet = .profile
        } else if launch.showsPeople {
            initialSheet = .people
        } else if launch.showsPlace {
            initialSheet = .place
        } else if launch.showsConsent {
            initialSheet = .consent
        } else if launch.showsWakeSheet {
            let sampleAlarm = DeviceAlarm(id: "a1", hour: 6, minute: 45, days: [1, 2, 3, 4, 5], window: 30, on: true, tone: 0, sunrise: 10, volume: 70)
            initialSheet = .wake(sampleAlarm, isNew: false)
        } else if launch.showsAlarmConflict {
            let sampleAlarm = DeviceAlarm(id: "a1", hour: 6, minute: 45, days: [1, 2, 3, 4, 5], window: 30, on: true, tone: 1, sunrise: 10, volume: 70)
            initialSheet = .alarmEditor(sampleAlarm, isNew: false, conflictMessage: "Revision conflict: alarms changed on NOCTIS (rev 4 -> rev 5).")
        } else if launch.showsAlarmEditor {
            let sampleAlarm = DeviceAlarm(id: "a1", hour: 6, minute: 45, days: [1, 2, 3, 4, 5], window: 30, on: true, tone: 0, sunrise: 10, volume: 70)
            initialSheet = .alarmEditor(sampleAlarm, isNew: false, conflictMessage: nil)
        } else {
            initialSheet = nil
        }
        _sheet = State(initialValue: initialSheet)
    }

    private var actions: NoctisActions {
        NoctisActions(
            profile: { sheet = .profile },
            people: { sheet = .people },
            place: { sheet = .place },
            tab: { choose($0) },
            editAlarm: { openAlarmEditor($0) })
    }

    var body: some View {
        // One page at a time, cross-fading. A page you leave is closed, so VoiceOver and touch only ever meet the one in view.
        ZStack {
            switch tab {
            case .sleep: SleepTab().transition(.opacity)
            case .device: DeviceTab(path: $noctisPath).transition(.opacity)
            default: TonightTab().transition(.opacity)
            }
        }
        .animation(Pace.page, value: tab)
        .sheet(isPresented: Binding(get: { !noctisPath.isEmpty }, set: { if !$0 { noctisPath = [] } })) {
            NavigationStack {
                Group {
                    switch noctisPath.last {
                    case .assistant: AssistantTab(pushed: true)
                    default: ConnectionsTab(pushed: true)
                    }
                }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Close") { noctisPath = [] }
                    }
                }
            }
        }
        .background(Ink.page.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) { QuietTabBar(tab: $tab) }
        .tint(Ink.accent)
        .environment(\.noctisActions, actions)
        .sheet(item: $sheet) { which in
            switch which {
            case .profile: ProfileSheet()
            case .people: PeopleSheet(initial: model.local.contacts)
            case .place: PlaceSheet()
            case .consent: ShareConsentSheet(mode: .ask)
            case .wake(let alarm, let isNew):
                WakeSheet(
                    alarm: alarm,
                    isNew: isNew,
                    commit: { result in await AlarmCoordinator.commit(result, on: model) },
                    allOptions: { sheet = .alarmEditor(alarm, isNew: isNew, conflictMessage: nil) })
            case .alarmEditor(let alarm, let isNew, let conflictMessage):
                AlarmSheet(
                    alarm: alarm,
                    isNew: isNew,
                    capabilities: model.remote?.capabilities ?? AlarmCapabilities(),
                    initialConflictMessage: conflictMessage,
                    commit: { result in
                        await AlarmCoordinator.commit(result, on: model)
                    },
                    latestAlarmVersion: { id in
                        model.alarms?.first(where: { $0.id == id })
                    }
                )
            }
        }
        .fullScreenCover(isPresented: nightShowing) {
            SleepModeView()
                .environment(\.noctisActions, actions)
        }
    }

    private var nightShowing: Binding<Bool> {
        Binding(get: { sleep.state != .idle }, set: { showing in if !showing { sleep.closeMorning() } })
    }

    private func openAlarmEditor(_ alarm: DeviceAlarm?) {
        guard model.alarms != nil else {
            choose(.device)
            return
        }
        if let alarm {
            sheet = .wake(alarm, isNew: false)
        } else {
            var fresh = DeviceAlarm()
            fresh.tone = 0
            fresh.sunrise = 10
            fresh.minute = 15
            sheet = .wake(fresh, isNew: true)
        }
    }

    private func choose(_ next: MainTab) {
        let target = next.tab
        if target != tab { withAnimation(Pace.page) { tab = target } }
        if target == .device { noctisPath = next == target ? [] : [next] }
    }
}
