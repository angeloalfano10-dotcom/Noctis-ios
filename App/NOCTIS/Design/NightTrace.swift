import SwiftUI
import NoctisCore

/// A night drawn as one thin line: how loud the room was, left to right from lights out to waking, with an amber dot on each
/// short burst of sound. Stretches NOCTIS did not hear are gaps in the line, never quiet.
struct NightTrace {
    /// Unit coordinates (x and y from 0 to 1, y down). Each inner array is a stretch of the line without a gap.
    var segments: [[CGPoint]] = []
    var dots: [CGPoint] = []

    static func make(_ night: SleepNight, columns: Int = 120) -> NightTrace {
        guard columns > 4, !night.epochs.isEmpty else { return NightTrace() }
        let begin = night.start
        let span = max(night.end.timeIntervalSince(begin), SleepEpoch.seconds * Double(columns))
        var level = [Double](repeating: 0, count: columns)
        var bursts = [Int](repeating: 0, count: columns)
        var seen = [Int](repeating: 0, count: columns)
        for epoch in night.epochs {
            let at = epoch.start.timeIntervalSince(begin)
            guard at >= 0 else { continue }
            let i = min(columns - 1, Int(at / span * Double(columns)))
            level[i] += epoch.level
            bursts[i] += epoch.movements
            seen[i] += 1
        }
        // A smooth ripple for the room, a spike where something was heard.
        var heights = [Double?](repeating: nil, count: columns)
        for i in 0..<columns where seen[i] > 0 {
            let mean = level[i] / Double(seen[i])
            let room = min(mean / 30, 1) * 0.08
            let burst = bursts[i] > 0 ? min(0.2 + Double(bursts[i]) * 0.06, 0.46) : 0
            heights[i] = 0.78 - room - burst
        }
        var out = NightTrace()
        var run: [CGPoint] = []
        for i in 0..<columns {
            guard let y = heights[i] else {
                if run.count > 1 { out.segments.append(run) }
                run = []
                continue
            }
            // Averaged with its neighbours, so the quiet part is a ripple and not a comb.
            let near = (-3...3).compactMap { k -> Double? in
                let j = i + k
                guard j >= 0, j < columns, bursts[j] == 0 else { return nil }
                return heights[j]
            }
            let smooth = bursts[i] > 0 || near.isEmpty ? y : near.reduce(0, +) / Double(near.count)
            run.append(CGPoint(x: Double(i) / Double(columns - 1), y: smooth))
        }
        if run.count > 1 { out.segments.append(run) }

        // The strongest bursts get a dot, never two close together.
        let ranked = (0..<columns).filter { bursts[$0] > 0 }.sorted { bursts[$0] > bursts[$1] }
        var chosen: [Int] = []
        for i in ranked where chosen.allSatisfy({ abs($0 - i) >= 5 }) && chosen.count < 8 { chosen.append(i) }
        for i in chosen.sorted() {
            if let y = heights[i] { out.dots.append(CGPoint(x: Double(i) / Double(columns - 1), y: y)) }
        }
        return out
    }
}

struct NightTraceView: View {
    let night: SleepNight
    var height: CGFloat = 84

    var body: some View {
        let trace = NightTrace.make(night)
        Canvas { context, size in
            func point(_ p: CGPoint) -> CGPoint { CGPoint(x: 3 + p.x * (size.width - 6), y: p.y * size.height) }
            for segment in trace.segments {
                var path = Path()
                for (index, p) in segment.enumerated() {
                    if index == 0 { path.move(to: point(p)) } else { path.addLine(to: point(p)) }
                }
                context.stroke(path, with: .color(Ink.primary), style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
            }
            for dot in trace.dots {
                let c = point(dot)
                context.fill(Path(ellipseIn: CGRect(x: c.x - 4.5, y: c.y - 4.5, width: 9, height: 9)), with: .color(Quiet.amber))
            }
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .accessibilityElement()
        .accessibilityLabel("Room sound through the night. Amber dots mark short bursts of sound.")
    }
}
