import SwiftUI
import NoctisCore

/// The faint light behind every screen. It follows the evening: amber at dusk and dawn, blue in the small hours, quiet in
/// the day. The colours are the site's own; only how much of each, and where it sits, moves.
struct PageBackground: View {
    @Environment(\.noctisNow) private var adjustNow
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            let glow = Atmosphere.glow(at: adjustNow(timeline.date))
            let strength = reduceTransparency ? 0.5 : 1.0
            Canvas { context, size in
                let reach = max(size.width, size.height)
                func light(_ color: Color, _ amount: Double, x: Double, y: Double, radius: CGFloat) {
                    let center = CGPoint(x: size.width * x, y: size.height * y)
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .radialGradient(
                        Gradient(colors: [color.opacity(amount * strength), color.opacity(0)]),
                        center: center, startRadius: 0, endRadius: radius))
                }
                light(Ink.sunBlue, glow.blue, x: glow.blueX, y: glow.blueY, radius: reach * 0.46)
                light(Ink.amber, glow.amber, x: glow.amberX, y: glow.amberY, radius: reach * 0.62)
            }
        }
        .background(Ink.night)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

extension View {
    /// A surface that floats over the page: Liquid Glass where the system has it, a blurred material with a hairline before.
    @ViewBuilder
    func floatingSurface<S: Shape>(_ shape: S) -> some View {
        if #available(iOS 26, *) {
            self.glassEffect(.regular, in: shape)
        } else {
            self.background(.ultraThinMaterial, in: shape)
                .overlay(shape.stroke(Ink.hair, lineWidth: 0.5))
        }
    }
}
