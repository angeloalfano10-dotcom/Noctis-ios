import SwiftUI
import NoctisCore

/// The night sky NOCTIS lives in: deep blue-black, a little light that follows the real time of day (amber at dusk and dawn,
/// blue in the small hours, nearly gone at noon) and a scatter of stars that come out in the evening. It is the one decorated
/// thing in the app: the window on the Tonight and NOCTIS tabs, and the whole of the first screen. It is dark in Light mode too,
/// the way a window onto the night is.
struct NightSky: View {
    @Environment(\.noctisNow) private var adjustNow
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    /// How much stronger than the faint light the site uses the glow is drawn: a small window needs more to read.
    var strength: Double = 2.4

    private struct Star {
        let x: Double
        let y: Double
        let radius: Double
        let alpha: Double
    }

    /// The same stars every time, so the sky doesn't shuffle when the screen redraws.
    private static let stars: [Star] = {
        var seed: UInt64 = 0x9E37_79B9_7F4A_7C15
        func next() -> Double {
            seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return Double((seed >> 33) & 0xFFFFFF) / Double(0x1000000)
        }
        return (0..<64).map { _ in Star(x: next(), y: next(), radius: 0.45 + next() * 0.75, alpha: 0.25 + next() * 0.6) }
    }()

    /// 1 in the small hours, a quarter in the middle of the day.
    private static func starlight(minute: Double) -> Double {
        let hour = minute / 60
        let fromMidnight = min(hour, 24 - hour)
        let t = min(max((fromMidnight - 4) / 6, 0), 1)
        return 1 - 0.75 * t * t * (3 - 2 * t)
    }

    var body: some View {
        TimelineView(.everyMinute) { timeline in
            let now = adjustNow(timeline.date)
            let glow = Atmosphere.glow(at: now)
            let amount = reduceTransparency ? 0.5 : 1.0
            let starlight = Self.starlight(minute: Atmosphere.minuteOfDay(now)) * amount
            Canvas { context, size in
                let rect = CGRect(origin: .zero, size: size)
                context.fill(Path(rect), with: .linearGradient(
                    Gradient(colors: [Color(hex: 0x070812), Color(hex: 0x141018)]),
                    startPoint: CGPoint(x: size.width / 2, y: 0), endPoint: CGPoint(x: size.width / 2, y: size.height)))

                let reach = max(size.width, size.height)
                func light(_ color: Color, _ opacity: Double, x: Double, y: Double, radius: CGFloat) {
                    let center = CGPoint(x: size.width * x, y: size.height * y)
                    context.fill(Path(rect), with: .radialGradient(
                        Gradient(colors: [color.opacity(min(opacity, 0.85)), color.opacity(0)]),
                        center: center, startRadius: 0, endRadius: radius))
                }
                light(Ink.sky, glow.blue * strength * amount, x: glow.blueX, y: glow.blueY, radius: reach * 0.75)
                light(Ink.lamp, glow.amber * strength * amount, x: glow.amberX, y: glow.amberY, radius: reach * 0.9)

                for star in Self.stars {
                    let center = CGPoint(x: star.x * size.width, y: star.y * size.height * 0.8)
                    let r = star.radius
                    context.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)),
                                 with: .color(Color.white.opacity(star.alpha * starlight)))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A rounded window onto the night, for the one thing a tab is about: NOCTIS and how it is. What goes in it is set in white.
struct NightWindow<Content: View>: View {
    var corner: CGFloat = 30
    private let content: Content

    init(corner: CGFloat = 30, @ViewBuilder content: () -> Content) {
        self.corner = corner
        self.content = content()
    }

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: corner, style: .continuous) }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { NightSky() }
            .clipShape(shape)
            .overlay(shape.strokeBorder(Color.white.opacity(0.10), lineWidth: 1))
            .environment(\.colorScheme, .dark)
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
                .overlay(shape.stroke(Ink.separator, lineWidth: 0.5))
        }
    }
}
