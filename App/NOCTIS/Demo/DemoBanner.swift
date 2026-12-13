#if DEBUG
import SwiftUI

/// Said on every demo screen, so sample data can't be mistaken for the real thing.
struct DemoBanner: View {
    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(Ink.accent).frame(width: 8, height: 8).accessibilityHidden(true)
            Text("Demo, sample data").noctis(.small, .primary)
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 34)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Ink.separator, lineWidth: 0.5))
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Demo mode. Sample data.")
    }
}
#endif
