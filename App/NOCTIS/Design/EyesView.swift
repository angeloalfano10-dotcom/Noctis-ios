import SwiftUI
import NoctisCore

/// Draws the two eyes of NOCTIS: white domes that blink, glance and hop. Never a mouth, eyebrows or pupils.
/// Everything that moves comes from the controller; with Reduce Motion on the eyes stay still.
struct EyesView: View {
    let controller: EyesController
    /// How much soft light the eyes throw around themselves, 0 to 1.
    var bloom: Double = 0
    var color: Color = .white

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? 0.05 : nil, paused: scenePhase != .active)) { timeline in
            Canvas { context, size in
                let pose = controller.pose(at: timeline.date.timeIntervalSinceReferenceDate)
                let domes = EyesLayout.domes(for: pose, width: Double(size.width), height: Double(size.height))
                for d in domes {
                    if bloom > 0 {
                        let center = CGPoint(x: d.x + d.width / 2, y: d.y + d.height / 2)
                        let radius = CGFloat(d.width) * 1.7
                        let halo = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                        context.fill(halo, with: .radialGradient(
                            Gradient(colors: [color.opacity(0.20 * bloom), color.opacity(0)]),
                            center: center, startRadius: 0, endRadius: radius))
                    }
                    context.fill(Path(dome: d), with: .color(color))
                }
            }
        }
        .onAppear { controller.animator.reduceMotion = reduceMotion }
        .onChange(of: reduceMotion) { _, now in controller.animator.reduceMotion = now }
        .accessibilityHidden(true)
    }
}

/// Two eyes that look from side to side: what the app shows while it waits, in place of a spinner.
struct EyesLoader: View {
    var width: CGFloat = 64
    var color: Color = Ink.secondary
    @State private var controller = EyesController(mood: .think, seed: 3)

    var body: some View {
        EyesView(controller: controller, color: color)
            .frame(width: width, height: width * 0.5)
    }
}

/// The two small dots the site puts in front of its first line.
struct EyeDots: View {
    var color: Color = Ink.primary
    var dot: CGFloat = 8

    var body: some View {
        HStack(spacing: dot * 0.55) {
            Circle().fill(color).frame(width: dot, height: dot)
            Circle().fill(color).frame(width: dot, height: dot)
        }
        .accessibilityHidden(true)
    }
}
