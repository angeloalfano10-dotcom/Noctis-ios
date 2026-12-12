import SwiftUI
import NoctisCore

/// The recycled-filament case of NOCTIS from the front: off-white with a fine speckle, a flush black screen, a top edge that
/// catches the light. Drawn once; the eyes sit on top of it. The proportions are the Android app's, which are the device's
/// (90 x 85 x 91 mm, so close to square).
struct DeviceCase: View {
    private static let specks = CaseSpeckle.points()

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height

            // The floor under it.
            let shadow = CGRect(x: w * 0.02, y: h * 0.90, width: w * 0.96, height: h * 0.12)
            context.fill(Path(ellipseIn: shadow), with: .radialGradient(
                Gradient(colors: [Color(hex: 0x000000, alpha: 0.6), .clear]),
                center: CGPoint(x: w / 2, y: h * 0.97), startRadius: 0, endRadius: w * 0.55))

            // The case.
            let body = CGRect(x: w * 0.04, y: h * 0.02, width: w * 0.92, height: h * 0.92)
            let radius = body.width * 0.1
            let caseShape = Path(roundedRect: body, cornerRadius: radius, style: .continuous)
            context.fill(caseShape, with: .linearGradient(
                Gradient(colors: [Color(hex: 0xF1EEE9), Color(hex: 0xDCD7D0)]),
                startPoint: CGPoint(x: 0, y: body.minY), endPoint: CGPoint(x: 0, y: body.maxY)))

            // The fine speckle of the recycled filament.
            for s in Self.specks {
                let p = CGPoint(x: body.minX + radius * 0.4 + CGFloat(s.x) * (body.width - radius * 0.8),
                                y: body.minY + radius * 0.4 + CGFloat(s.y) * (body.height - radius * 0.8))
                let r = w * (0.0025 + CGFloat(s.k) * 0.003)
                let tone = s.k > 0.6 ? Color(hex: 0x766E66, alpha: 0.25) : Color(hex: 0x9D958D, alpha: 0.165)
                context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(tone))
            }

            // The top edge catches the light.
            let edge = CGRect(x: body.minX, y: body.minY, width: body.width, height: radius * 1.4)
            context.fill(Path(roundedRect: edge, cornerRadius: radius, style: .continuous), with: .linearGradient(
                Gradient(colors: [Color(hex: 0xFFFFFF, alpha: 0.4), .clear]),
                startPoint: CGPoint(x: 0, y: edge.minY), endPoint: CGPoint(x: 0, y: edge.maxY)))

            // The screen, flush with the case.
            let screen = CGRect(x: body.minX + body.width * 0.115, y: body.minY + body.height * 0.105,
                                width: body.width * 0.77, height: body.height * 0.73)
            let corner = screen.width * 0.045
            context.fill(Path(roundedRect: screen, cornerRadius: corner, style: .continuous), with: .color(Color(hex: 0x050506)))
            let gloss = CGRect(x: screen.minX, y: screen.minY, width: screen.width, height: screen.height * 0.45)
            context.fill(Path(roundedRect: gloss, cornerRadius: corner, style: .continuous), with: .linearGradient(
                Gradient(colors: [Color(hex: 0xFFFFFF, alpha: 0.08), .clear]),
                startPoint: CGPoint(x: 0, y: gloss.minY), endPoint: CGPoint(x: 0, y: gloss.maxY)))
        }
        .accessibilityHidden(true)
    }
}

/// NOCTIS itself, on screen. The eyes follow a finger on it and the phone's tilt, and a tap makes them hop.
struct DeviceView: View {
    var mood: EyeMood = .rest
    /// Starts with the eyes shut and opens them a moment later.
    var wakeUp = false
    /// Whether it answers touch and tilt. Off for the small ones that are only decoration.
    var interactive = true
    /// Changes whenever the screen wants the eyes to hop (after linking, say).
    var hopSignal = 0
    var bloom: Double = 0.5

    @State private var controller: EyesController

    init(mood: EyeMood = .rest, wakeUp: Bool = false, interactive: Bool = true, hopSignal: Int = 0, bloom: Double = 0.5, seed: UInt64 = 1) {
        self.mood = mood
        self.wakeUp = wakeUp
        self.interactive = interactive
        self.hopSignal = hopSignal
        self.bloom = bloom
        _controller = State(initialValue: EyesController(mood: mood, seed: seed, wakeUp: wakeUp))
    }

    /// Where the middle of the eyes sit, from the top of the device.
    private static let eyesCenterY: CGFloat = 0.4623
    private static let eyesFrame: CGFloat = 0.42

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                DeviceCase()
                EyesView(controller: controller, bloom: bloom)
                    .frame(width: w * Self.eyesFrame, height: h * Self.eyesFrame)
                    .position(x: w / 2, y: h * Self.eyesCenterY)
                if interactive {
                    TouchTracker(onMove: { look(at: $0, in: $1) }, onEnd: { lift(travelled: $0) })
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .aspectRatio(0.99, contentMode: .fit)
        .onAppear { controller.setTilt(interactive) }
        .onDisappear { controller.setTilt(false) }
        .onChange(of: mood) { _, now in controller.animator.mood = now }
        .onChange(of: hopSignal) { _, _ in controller.hop() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("NOCTIS")
        .accessibilityHint(interactive ? "Makes its eyes hop" : "")
        .accessibilityAddTraits(interactive ? .isButton : [])
        .accessibilityAction { if interactive { controller.hop() } }
    }

    /// A finger is on the device: the eyes look toward it.
    private func look(at point: CGPoint, in size: CGSize) {
        guard size.width > 0, size.height > 0 else { return }
        controller.lookToward(x: Double((point.x / size.width - 0.5) * 2.4),
                              y: Double((point.y / size.height - Self.eyesCenterY) * 2.4))
    }

    /// The finger is gone. A touch that hardly moved was a tap: the eyes hop.
    private func lift(travelled: CGSize) {
        controller.lookAway()
        if hypot(travelled.width, travelled.height) < 10 { controller.hop() }
    }
}

#if DEBUG
#Preview("Device") {
    ZStack {
        Ink.night.ignoresSafeArea()
        DeviceView(wakeUp: true).padding(40)
    }
}
#endif
