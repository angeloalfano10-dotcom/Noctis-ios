#if DEBUG
import SwiftUI

/// Said on every demo screen, so sample data can't be mistaken for the real thing.
struct DemoBanner: View {
    var body: some View {
        Text("Demo, sample data")
            .noctis(.small, .amber)
            .padding(.horizontal, 12)
            .frame(minHeight: 24)
            .background(Capsule().fill(Ink.amber.opacity(0.14)))
            .overlay(Capsule().strokeBorder(Ink.amber.opacity(0.4), lineWidth: 1))
            .allowsHitTesting(false)
            .accessibilityLabel("Demo mode. Sample data.")
    }
}
#endif
