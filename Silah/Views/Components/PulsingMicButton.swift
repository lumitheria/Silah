import SwiftUI

/// زر المايك الكبير: لما يسمع، تطلع منه موجات نبض
struct PulsingMicButton: View {
    let isListening: Bool
    let action: () -> Void
    var size: CGFloat = 240
    var providesFeedback = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            ZStack {
                // موجات النبض: تتحرك بس وهو يسمع
                TimelineView(.animation(paused: !isListening || reduceMotion)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    ZStack {
                        ForEach(0..<2) { i in
                            let phase = ((t / 1.8) + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
                            Circle()
                                .fill(Color.silaSoft)
                                .frame(width: size, height: size)
                                .scaleEffect(1 + phase * 0.35)
                                .opacity(isListening && !reduceMotion ? (1 - phase) * 0.7 : 0)
                        }
                    }
                }

                Circle().fill(Color.silaRing).frame(width: size, height: size)
                Circle().fill(Color.silaSoft).frame(width: size * 0.9, height: size * 0.9)
                Circle()
                    .fill(Color.silaPrimary.shadow(.inner(color: .black.opacity(0.35), radius: 10, x: 0, y: 6)))
                    .frame(width: size * 0.78, height: size * 0.78)
                    .scaleEffect(isListening ? 1 : 0.96)
                    .animation(.easeInOut(duration: 0.3), value: isListening)

                Image(systemName: isListening ? "mic.fill" : "mic.slash")
                    .font(.system(size: size * 0.3))
                    .foregroundStyle(.white)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(width: size * 1.4, height: size * 1.4)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact, trigger: isListening) { _, _ in providesFeedback }
        .accessibilityLabel(isListening ? "إيقاف الاستماع مؤقتًا" : "تشغيل الاستماع")
    }
}

#Preview {
    PulsingMicButton(isListening: true) {}
}

/// دائرة حافتها موجات ناعمة تدخل للداخل بس (يستخدمها MicOrb)
struct WavyCircle: Shape {
    var time: Double
    var depth: CGFloat

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        var p = Path()
        for s in 0...120 {
            let a = Double(s) / 120 * 2 * .pi
            let w = 0.5 + 0.5 * (0.6 * sin(3 * a + time * 2) + 0.4 * sin(5 * a - time * 1.6))
            let rr = r * (1 - depth * CGFloat(w))
            let pt = CGPoint(x: c.x + rr * cos(a), y: c.y + rr * sin(a))
            s == 0 ? p.move(to: pt) : p.addLine(to: pt)
        }
        p.closeSubpath()
        return p
    }
}
