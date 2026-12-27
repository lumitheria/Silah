import SwiftUI

/// The Silah logo: an ear, sound bars and waves, drawn on a 100 × 100 grid.
struct EarLogo: View {
    var isAnimating = false

    private static let blue = Color(red: 0.50, green: 0.62, blue: 0.73)
    private static let lightBlue = Color(red: 0.69, green: 0.76, blue: 0.86)
    private static let purple = Color(red: 0.59, green: 0.56, blue: 0.76)
    private static let lilac = Color(red: 0.75, green: 0.74, blue: 0.87)
    private static let blush = Color(red: 0.87, green: 0.82, blue: 0.80)
    private static let sand = Color(red: 0.93, green: 0.83, blue: 0.71)

    private static let bars: [(x: CGFloat, height: CGFloat, color: Color)] = [
        (60.8, 12, blue), (66, 22, sand), (71.5, 14, purple), (76.5, 8, blue),
        (81.5, 12, blush), (87, 22, purple), (92, 15, blue), (97.5, 9, blush)
    ]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: !isAnimating)) { timeline in
            Canvas { context, size in
                let scale = min(size.width, size.height) / 100
                context.scaleBy(x: scale, y: scale)
                draw(in: context, time: isAnimating ? timeline.date.timeIntervalSinceReferenceDate : nil)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }

    private func draw(in context: GraphicsContext, time: Double?) {
        func stroke(_ path: Path, _ shading: GraphicsContext.Shading, _ width: CGFloat) {
            context.stroke(path, with: shading, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
        }
        func gradient(_ top: Color, from start: CGFloat, to end: CGFloat) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors: [top, Self.purple]),
                            startPoint: CGPoint(x: 0, y: start), endPoint: CGPoint(x: 0, y: end))
        }

        stroke(Self.outerEar, gradient(Self.lightBlue, from: 14, to: 88), 6)
        stroke(Self.middleEar, .color(Self.blush), 5)
        stroke(Self.innerEar, gradient(Self.blue, from: 38, to: 70), 5)

        for (index, bar) in Self.bars.enumerated() {
            let wave = time.map { 0.75 + 0.35 * sin($0 * 6 + Double(index)) } ?? 1
            let half = max(bar.height * wave / 2 - 1.4, 0.5)
            stroke(Self.line(from: CGPoint(x: bar.x, y: 46 - half), to: CGPoint(x: bar.x, y: 46 + half)),
                   .color(bar.color), 2.8)
        }

        let colors = [Self.sand, Self.blue, Self.lilac]
        for (index, radius) in [CGFloat(19), 26, 33].enumerated() {
            stroke(Self.arc(center: CGPoint(x: 65, y: 34), radius: radius, from: -90, to: 0),
                   .color(colors[index]), 1.1)
            stroke(Self.arc(center: CGPoint(x: 34, y: 64), radius: radius - 1, from: 115, to: 180),
                   .color(colors[2 - index]), 1.1)
        }
    }

    private static func line(from start: CGPoint, to end: CGPoint) -> Path {
        var path = Path()
        path.move(to: start)
        path.addLine(to: end)
        return path
    }

    private static func arc(center: CGPoint, radius: CGFloat, from start: Double, to end: Double) -> Path {
        var path = Path()
        path.addArc(center: center, radius: radius,
                    startAngle: .degrees(start), endAngle: .degrees(end), clockwise: false)
        return path
    }

    private static func curve(_ start: (CGFloat, CGFloat), _ segments: [[CGFloat]], end: (CGFloat, CGFloat)? = nil) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: start.0, y: start.1))
        for s in segments {
            path.addCurve(to: CGPoint(x: s[4], y: s[5]),
                          control1: CGPoint(x: s[0], y: s[1]), control2: CGPoint(x: s[2], y: s[3]))
        }
        if let end { path.addLine(to: CGPoint(x: end.0, y: end.1)) }
        return path
    }

    private static let outerEar = curve((61, 31), [
        [58, 20, 50, 14.5, 39, 14.5], [24, 14.5, 14.5, 25, 14.5, 39], [14.5, 52, 23, 57, 28, 70],
        [32, 81, 36, 88, 45, 88], [53, 88, 58.5, 83, 58.5, 77]
    ])
    private static let middleEar = curve((25, 46), [[23, 33, 29, 24.5, 38.5, 24.5], [45, 24.5, 50, 27, 52, 32]])
    private static let innerEar = curve((45, 38), [
        [38, 37, 33, 42, 33, 48], [33, 56, 41, 56, 43, 64], [45, 71, 50, 70, 53, 67]
    ], end: (59, 60.5))
}
