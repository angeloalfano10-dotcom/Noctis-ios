import SwiftUI
import NoctisCore

/// How NOCTIS is right now, in a dot and a few words.
struct StatusLine: View {
    @Environment(AppModel.self) private var model
    var centered = false
    /// Set in white, for the night window.
    var onNight = false

    private var condition: StatusDot.Condition {
        switch model.reach {
        case .online: return model.remote?.assistant == false ? .resting : .online
        case .checking: return .working
        case .offline, .unlinked: return .away
        }
    }

    private var text: String {
        switch model.reach {
        case .online: return model.remote?.assistant == true ? "Online" : "Online, assistant resting"
        case .checking: return "Checking"
        case .offline: return "Not reachable"
        case .unlinked: return "Not linked"
        }
    }

    private var textRole: InkRole {
        let lit = model.reach == .online
        if onNight { return lit ? .night : .nightSecondary }
        return lit ? .primary : .secondary
    }

    var body: some View {
        HStack(spacing: 8) {
            StatusDot(condition: condition, onNight: onNight)
            Text(text).noctis(.small, textRole)
        }
        .frame(maxWidth: centered ? .infinity : nil, alignment: centered ? .center : .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("NOCTIS: \(text)")
    }
}

/// Whether the eyes should be asleep: when NOCTIS can't be reached or isn't linked.
extension AppModel {
    var eyesAsleep: Bool { reach == .offline || reach == .unlinked }
}

/// "Saved on this phone" while changes wait for NOCTIS.
struct PendingNote: View {
    var body: some View {
        HStack(spacing: 10) {
            StatusDot(condition: .working)
            Text("Saved on this phone. It reaches NOCTIS when it’s back online.")
                .noctis(.small, .secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
