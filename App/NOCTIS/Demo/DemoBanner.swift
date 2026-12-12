#if DEBUG
import SwiftUI

/// Said on every demo screen, so sample data can't be mistaken for the real thing.
struct DemoBanner: View {
    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(Ink.amber).frame(width: 8, height: 8).accessibilityHidden(true)
            Text("Demo, sample data").noctis(.small, .amber)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Metric.margin)
        .frame(minHeight: 30)
        .background(Ink.night.ignoresSafeArea(edges: .top))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Demo mode. Sample data.")
    }
}
#endif
