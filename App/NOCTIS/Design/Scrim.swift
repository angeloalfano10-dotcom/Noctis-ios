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

/// A fade from the sheet's own colour to nothing, for the top of a sheet: text scrolling up goes under the grabber and the
/// close button without colliding with them.
struct SheetTopFade: View {
    var height: CGFloat = 64

    var body: some View {
        LinearGradient(stops: [
            .init(color: Ink.night, location: 0),
            .init(color: Ink.night.opacity(0.94), location: 0.55),
            .init(color: Ink.night.opacity(0), location: 1),
        ], startPoint: .top, endPoint: .bottom)
        .frame(height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
