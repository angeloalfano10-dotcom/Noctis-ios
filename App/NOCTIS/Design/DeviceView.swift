import SwiftUI
import NoctisCore

/// The recycled-filament case of NOCTIS from the front, drawn the way the real one looks up close: off-white with a fine
/// speckle and the faint lines a 3D printer leaves, softly rounded edges that catch the light, a recessed black screen behind
/// glass, the light sensor above it and the wordmark pressed into the chin. The more room it has, the more of that detail
/// it draws; the eyes sit on top. The proportions are the device's (90 x 85 x 91 mm, so close to square).
struct DeviceCase: View {
    private static let specks = CaseSpeckle.points()

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            /// How much fine detail the size can carry: none on a tab-bar icon, all of it on the welcome screen.
            let fine = min(max((w - 90) / 160, 0), 1)

            // MARK: The floor

            // A wide, soft shadow and a tight dark one where the case meets the table.
            let ambient = CGRect(x: -w * 0.04, y: h * 0.86, width: w * 1.08, height: h * 0.18)
            context.fill(Path(ellipseIn: ambient), with: .radialGradient(
                Gradient(colors: [Color.black.opacity(0.45), .clear]),
                center: CGPoint(x: w / 2, y: h * 0.95), startRadius: 0, endRadius: w * 0.58))
            let contact = CGRect(x: w * 0.08, y: h * 0.925, width: w * 0.84, height: h * 0.04)
            context.fill(Path(ellipseIn: contact), with: .radialGradient(
                Gradient(colors: [Color.black.opacity(0.7), .clear]),
                center: CGPoint(x: w / 2, y: h * 0.945), startRadius: 0, endRadius: w * 0.44))

            // MARK: The case

            let body = CGRect(x: w * 0.04, y: h * 0.02, width: w * 0.92, height: h * 0.92)
            let radius = body.width * 0.1
            let caseShape = Path(roundedRect: body, cornerRadius: radius, style: .continuous)
            context.fill(caseShape, with: .linearGradient(
                Gradient(stops: [.init(color: Color(hex: 0xF4F1EC), location: 0), .init(color: Color(hex: 0xE9E5DF), location: 0.45),
                                 .init(color: Color(hex: 0xD6D0C8), location: 1)]),
                startPoint: CGPoint(x: 0, y: body.minY), endPoint: CGPoint(x: 0, y: body.maxY)))

            context.drawLayer { layer in
                layer.clip(to: caseShape)
                // The sides turn away from the light.
                layer.fill(caseShape, with: .linearGradient(
                    Gradient(stops: [.init(color: Color.black.opacity(0.10), location: 0), .init(color: .clear, location: 0.14),
                                     .init(color: .clear, location: 0.86), .init(color: Color.black.opacity(0.13), location: 1)]),
                    startPoint: CGPoint(x: body.minX, y: 0), endPoint: CGPoint(x: body.maxX, y: 0)))
                // The lamp-warm light the room throws on its lower half.
                layer.fill(caseShape, with: .radialGradient(
                    Gradient(colors: [Color(hex: 0xFFB36B).opacity(0.08), .clear]),
                    center: CGPoint(x: body.midX, y: body.maxY), startRadius: 0, endRadius: body.width * 0.7))

                // The layer lines of the print, so faint they are felt more than seen.
                if fine > 0 {
                    let step = max(1.2, h * 0.0075)
                    var y = body.minY + step
                    var line = Path()
                    while y < body.maxY {
                        line.move(to: CGPoint(x: body.minX, y: y))
                        line.addLine(to: CGPoint(x: body.maxX, y: y))
                        y += step
                    }
                    layer.stroke(line, with: .color(Color(hex: 0x6E665E).opacity(0.05 * fine)), lineWidth: 0.5)
                }

                // The fine speckle of the recycled filament.
                for s in Self.specks {
                    let p = CGPoint(x: body.minX + radius * 0.4 + CGFloat(s.x) * (body.width - radius * 0.8),
                                    y: body.minY + radius * 0.4 + CGFloat(s.y) * (body.height - radius * 0.8))
                    let r = w * (0.0025 + CGFloat(s.k) * 0.003)
                    let tone = s.k > 0.6 ? Color(hex: 0x766E66, alpha: 0.25) : Color(hex: 0x9D958D, alpha: 0.165)
                    layer.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)), with: .color(tone))
                }
            }

            // The rounded edge: light along the top, a darker line where it turns under at the bottom.
            context.stroke(Path(roundedRect: body.insetBy(dx: 0.75, dy: 0.75), cornerRadius: radius - 0.75, style: .continuous),
                           with: .linearGradient(
                               Gradient(stops: [.init(color: Color.white.opacity(0.95), location: 0), .init(color: Color.white.opacity(0.2), location: 0.3),
                                                .init(color: Color.black.opacity(0.06), location: 0.7), .init(color: Color.black.opacity(0.22), location: 1)]),
                               startPoint: CGPoint(x: 0, y: body.minY), endPoint: CGPoint(x: 0, y: body.maxY)),
                           lineWidth: max(1, w * 0.006))
            let top = CGRect(x: body.minX, y: body.minY, width: body.width, height: radius * 1.4)
            context.fill(Path(roundedRect: top, cornerRadius: radius, style: .continuous), with: .linearGradient(
                Gradient(colors: [Color.white.opacity(0.45), .clear]),
                startPoint: CGPoint(x: 0, y: top.minY), endPoint: CGPoint(x: 0, y: top.maxY)))

            // MARK: The screen

            let screen = CGRect(x: body.minX + body.width * 0.115, y: body.minY + body.height * 0.105,
                                width: body.width * 0.77, height: body.height * 0.73)
            let corner = screen.width * 0.045
            // The lip the glass sits in: a shadow above, where it is recessed, and light caught on its lower edge.
            let lip = screen.insetBy(dx: -w * 0.012, dy: -w * 0.012)
            context.fill(Path(roundedRect: lip, cornerRadius: corner + w * 0.012, style: .continuous), with: .linearGradient(
                Gradient(colors: [Color(hex: 0xB8B1A8), Color(hex: 0xEDE9E3)]),
                startPoint: CGPoint(x: 0, y: lip.minY), endPoint: CGPoint(x: 0, y: lip.maxY)))
            let glass = Path(roundedRect: screen, cornerRadius: corner, style: .continuous)
            context.fill(glass, with: .radialGradient(
                Gradient(colors: [Color(hex: 0x0B0C10), Color(hex: 0x030304)]),
                center: CGPoint(x: screen.midX, y: screen.minY + screen.height * 0.47), startRadius: 0, endRadius: screen.width * 0.75))

            context.drawLayer { layer in
                layer.clip(to: glass)
                // The pixels of the 480 x 480 panel, only where there is room to see them.
                if fine > 0.5 {
                    let pitch = max(2, screen.width / 120)
                    var grid = Path()
                    var x = screen.minX + pitch
                    while x < screen.maxX { grid.move(to: CGPoint(x: x, y: screen.minY)); grid.addLine(to: CGPoint(x: x, y: screen.maxY)); x += pitch }
                    var y = screen.minY + pitch
                    while y < screen.maxY { grid.move(to: CGPoint(x: screen.minX, y: y)); grid.addLine(to: CGPoint(x: screen.maxX, y: y)); y += pitch }
                    layer.stroke(grid, with: .color(Color.white.opacity(0.018 * (fine - 0.5) * 2)), lineWidth: 0.4)
                }
                // The inner shadow under the top of the lip.
                layer.fill(glass, with: .linearGradient(
                    Gradient(colors: [Color.black.opacity(0.8), .clear]),
                    startPoint: CGPoint(x: 0, y: screen.minY), endPoint: CGPoint(x: 0, y: screen.minY + screen.height * 0.06)))
                // The glass: a soft sheen across the top and one long diagonal reflection of the room.
                layer.fill(Path(CGRect(x: screen.minX, y: screen.minY, width: screen.width, height: screen.height * 0.42)),
                           with: .linearGradient(Gradient(colors: [Color.white.opacity(0.075), .clear]),
                                                 startPoint: CGPoint(x: 0, y: screen.minY), endPoint: CGPoint(x: 0, y: screen.minY + screen.height * 0.42)))
                var streak = Path()
                streak.move(to: CGPoint(x: screen.minX + screen.width * 0.58, y: screen.minY))
                streak.addLine(to: CGPoint(x: screen.minX + screen.width * 0.76, y: screen.minY))
                streak.addLine(to: CGPoint(x: screen.minX + screen.width * 0.30, y: screen.maxY))
                streak.addLine(to: CGPoint(x: screen.minX + screen.width * 0.12, y: screen.maxY))
                streak.closeSubpath()
                layer.fill(streak, with: .linearGradient(
                    Gradient(colors: [Color.white.opacity(0.055), Color.white.opacity(0.0)]),
                    startPoint: CGPoint(x: screen.maxX, y: screen.minY), endPoint: CGPoint(x: screen.minX, y: screen.maxY)))
            }
            context.stroke(glass, with: .color(Color.white.opacity(0.06)), lineWidth: 0.6)

            // MARK: Small things

            if fine > 0 {
                // The light sensor, above the screen on the right.
                let sensorR = max(1.2, w * 0.011)
                let sensor = CGPoint(x: screen.maxX - screen.width * 0.08, y: body.minY + body.height * 0.055)
                context.fill(Path(ellipseIn: CGRect(x: sensor.x - sensorR, y: sensor.y - sensorR, width: sensorR * 2, height: sensorR * 2)),
                             with: .radialGradient(Gradient(colors: [Color(hex: 0x3A3632), Color(hex: 0x14110F)]),
                                                   center: CGPoint(x: sensor.x - sensorR * 0.3, y: sensor.y - sensorR * 0.3),
                                                   startRadius: 0, endRadius: sensorR))
                context.stroke(Path(ellipseIn: CGRect(x: sensor.x - sensorR, y: sensor.y - sensorR + 0.6, width: sensorR * 2, height: sensorR * 2)),
                               with: .color(Color.white.opacity(0.7 * fine)), lineWidth: 0.5)

                // The wordmark, pressed into the chin: a shadow along the top of each letter and light along the bottom.
                let mark = Text("offhours")
                    .font(.custom(ManropeWeight.bold.fontName, fixedSize: max(6, w * 0.042)))
                    .tracking(-0.2)
                let chin = CGPoint(x: body.midX, y: screen.maxY + (body.maxY - screen.maxY) * 0.52)
                context.draw(mark.foregroundStyle(Color.white.opacity(0.75 * fine)), at: CGPoint(x: chin.x, y: chin.y + 0.7))
                context.draw(mark.foregroundStyle(Color(hex: 0x8F877E).opacity(0.75 * fine)), at: chin)
            }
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
