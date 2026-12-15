import SwiftUI
import UIKit
import NoctisCore

/// Optional read-only Apple Health summary displayed separately from NOCTIS room-sound results.
/// Refusing Health access leaves alarms, Tonight, and room-sound reviews unaffected.
struct ExternalHealthCard: View {
    let referenceNight: SleepNight?
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var busy = false

    private var subtitle: String {
        switch model.externalSleepAccess {
        case .allowed: return "Read only, kept separate from NOCTIS"
        case .denied: return "Health access denied in Settings"
        case .notAsked: return "Optional, off by default"
        case .unavailable: return "Unavailable on this device"
        }
    }

    private var glyphBox: some View {
        Image(systemName: "heart.text.square")
            .font(.system(size: 21, weight: .semibold))
            .foregroundStyle(Ink.accent)
            .frame(width: 44, height: 44)
            .background(Ink.accent.opacity(0.14), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityHidden(true)
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Apple Health (external)")
                .noctis(.label)
                .fixedSize(horizontal: false, vertical: true)
            Text(subtitle)
                .noctis(.small, .secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder private var action: some View {
        switch model.externalSleepAccess {
        case .unavailable:
            EmptyView()
        case .denied:
            SmallPill(title: "Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        case .notAsked:
            if let night = referenceNight {
                SmallPill(title: "Connect", prominent: true, busy: busy) {
                    busy = true
                    Task {
                        await model.loadExternalSleep(for: night)
                        busy = false
                    }
                }
            }
        case .allowed:
            if let night = referenceNight {
                SmallPill(title: "Refresh", busy: busy) {
                    busy = true
                    Task {
                        await model.loadExternalSleep(for: night)
                        busy = false
                    }
                }
            }
        }
    }

    var body: some View {
        Tile {
            VStack(alignment: .leading, spacing: 14) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 14) {
                        glyphBox
                        words
                        Spacer(minLength: 8)
                        action
                    }
                    HStack(alignment: .top, spacing: 14) {
                        glyphBox
                        VStack(alignment: .leading, spacing: 12) {
                            words
                            action
                        }
                        Spacer(minLength: 0)
                    }
                }

                switch model.externalSleepAccess {
                case .allowed:
                    if let summary = model.externalSleepSummary {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Source: \(summary.sourceLabel)")
                                .noctis(.footnote, .secondary)
                            Text("Asleep in Health: \(sleepDuration(summary.asleepDuration)), in bed \(sleepDuration(summary.inBedDuration))")
                                .noctis(.small, .primary, tabular: true)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    } else {
                        Text("No Apple Health sleep record matched that night’s window. NOCTIS room estimates stay separate.")
                            .noctis(.small, .secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                case .denied:
                    Text("Health access is turned off. NOCTIS room reports, alarms, and weekly summaries keep working without it.")
                        .noctis(.small, .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                case .notAsked:
                    Text("Optionally read sleep analysis records from Apple Health to compare side by side. NOCTIS never merges them into room-sound numbers or writes to Health.")
                        .noctis(.small, .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                case .unavailable:
                    Text("Apple Health is not available here. NOCTIS room reports and alarms do not depend on Health.")
                        .noctis(.small, .secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}
