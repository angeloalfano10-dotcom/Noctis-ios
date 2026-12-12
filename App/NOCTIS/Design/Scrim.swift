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

/// A short fade from the sheet's own colour to nothing under the grabber: what scrolls up runs out softly instead of running
/// into the grabber and the close button. It is shorter than the space above the heading, so the heading at rest isn't touched.
struct SheetTopFade: View {
    var height: CGFloat = 26

    var body: some View {
        LinearGradient(stops: [
            .init(color: Ink.night, location: 0),
            .init(color: Ink.night, location: 0.3),
            .init(color: Ink.night.opacity(0), location: 1),
        ], startPoint: .top, endPoint: .bottom)
        .frame(height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
