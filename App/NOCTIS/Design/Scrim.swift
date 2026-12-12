import SwiftUI

/// The soft edge under the status bar and the header of a page. What scrolls up under it blurs and fades out, so it never
/// runs into the wordmark, the avatar or the clock. Where the system has its own edge effect (iOS 26) the page uses that
/// instead and this isn't drawn.
struct TopScrim: View {
    var body: some View {
        ZStack {
            Rectangle().fill(.ultraThinMaterial)
            Ink.night.opacity(0.6)
        }
        .mask {
            LinearGradient(stops: [
                .init(color: .black, location: 0),
                .init(color: .black, location: 0.7),
                .init(color: .clear, location: 1),
            ], startPoint: .top, endPoint: .bottom)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
