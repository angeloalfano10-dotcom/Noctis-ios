import SwiftUI

/// The sky of the night screen, painted the way NOCTIS paints it on its own screen: blue-black at the top, deep navy lower
/// down, a few faint stars, and a rose and peach light along the bottom edge that grows as the alarm gets nearer. Nothing in
/// it moves, so it can be a wallpaper.
struct NightHorizon: View {
    /// 0 when the night begins, 1 at the alarm.
    var dawn: Double
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                LinearGradient(stops: [
                    .init(color: Color(hex: 0x000810), location: 0),
                    .init(color: Color(hex: 0x050B22), location: 0.38),
                    .init(color: Color(hex: 0x10173A), location: 0.78),
                    .init(color: Color(hex: 0x181D48), location: 1),
                ], startPoint: .top, endPoint: .bottom)

                Stars().opacity(reduceTransparency ? 0.5 : 1)

                // The light below the horizon: peach at the very edge, then rose, then a violet that melts into the navy.
                EllipticalGradient(stops: [
                    .init(color: Color(hex: 0xFFB27A).opacity(0.95), location: 0),
                    .init(color: Color(hex: 0xE0725E).opacity(0.78), location: 0.22),
                    .init(color: Color(hex: 0x8A4668).opacity(0.5), location: 0.5),
                    .init(color: Color(hex: 0x2B2B66).opacity(0.22), location: 0.78),
                    .init(color: Color(hex: 0x181D48).opacity(0), location: 1),
                ], center: .bottom, startRadiusFraction: 0, endRadiusFraction: 1)
                    .frame(width: geo.size.width * 1.5, height: geo.size.height * 0.62)
                    .offset(y: geo.size.height * 0.2)
                    .opacity(0.4 + 0.6 * min(max(dawn, 0), 1))
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .accessibilityHidden(true)
    }

    /// The same few stars every time, dimmer toward the horizon.
    private struct Stars: View {
        var body: some View {
            Canvas { context, size in
                var seed: UInt64 = 0xA17C_55D3_09B1_6E42
                func next() -> Double {
                    seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
                    return Double((seed >> 33) & 0xFFFFFF) / Double(0x1000000)
                }
                for _ in 0..<46 {
                    let x = next() * size.width, y = next() * size.height * 0.62
                    let r = 0.5 + next() * 0.7
                    let fade = 1 - y / (size.height * 0.62) * 0.65
                    let a = (0.25 + next() * 0.5) * fade
                    context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                                 with: .color(Color(hex: 0xFAF8F4).opacity(a)))
                }
            }
        }
    }
}
