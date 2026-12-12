import Foundation

/// The tabs of the main screen.
enum MainTab: Hashable {
    case tonight, assistant, connections, device
}

/// Where a screen opens. Always the plain start in a real build; the debug demo sets it so each screen can be reached
/// directly (for screenshots and for working on one screen).
struct LaunchState {
    var tab: MainTab = .tonight
    var setupStep = 0
    var showsEmail = false
    var showsProfile = false
    var showsPeople = false
    var showsPlace = false
    var showsConsent = false
    var showsDesign = false

    static var current: LaunchState {
        #if DEBUG
        return Demo.launchState
        #else
        return LaunchState()
        #endif
    }
}
