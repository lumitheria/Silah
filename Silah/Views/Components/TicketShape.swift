import SwiftUI

/// A ticket with cut-out corners and an optional notch at the top.
struct TicketShape: Shape {
    var cornerRadius: CGFloat = 22
    var notchRadius: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        var path = Path()
        func cut(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, from start: Double, to end: Double) {
            path.addArc(center: CGPoint(x: x, y: y), radius: radius,
                        startAngle: .degrees(start), endAngle: .degrees(end), clockwise: true)
        }
        path.move(to: CGPoint(x: rect.minX + cornerRadius, y: rect.minY))
        if notchRadius > 0 { cut(rect.midX, rect.minY, notchRadius, from: 180, to: 0) }
        cut(rect.maxX, rect.minY, cornerRadius, from: 180, to: 90)
        cut(rect.maxX, rect.maxY, cornerRadius, from: 270, to: 180)
        cut(rect.minX, rect.maxY, cornerRadius, from: 360, to: 270)
        cut(rect.minX, rect.minY, cornerRadius, from: 90, to: 0)
        path.closeSubpath()
        return path
    }
}
