import SwiftUI

/// زر المايك الكبير:
/// - ما يسمع: الحلقات تتموّج للداخل عشان يحس اليوزر إنه زر ينضغط
/// - يسمع: حلقات ثابتة + موجات تطلع لبرا (زي الأصل)
struct MicOrb: View {
    var diameter: CGFloat
    var isListening = false
    var isPaused = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(diameter: CGFloat, isListening: Bool = false, isPaused: Bool = false) {
        self.diameter = diameter
        self.isListening = isListening
        self.isPaused = isPaused
    }

    var body: some View {
        ZStack {
            // الحلقات الخارجية: تتموّج بس في شاشة البداية
            TimelineView(.animation(paused: isListening || isPaused || reduceMotion)) { context in
                let moving = !isListening && !isPaused && !reduceMotion
                let t = moving ? context.date.timeIntervalSinceReferenceDate * 0.5 : 0
                ZStack {
                    WavyCircle(time: t, depth: moving ? 0.12 : 0)
                        .fill(Theme.mint)
                        .shadow(color: .black.opacity(0.2), radius: 4)
                    WavyCircle(time: t + 1.3, depth: moving ? 0.1 : 0)
                        .fill(Theme.softFill)
                        .padding(diameter * 0.045)
                }
            }
            Circle().fill(Theme.lavender.opacity(0.6)).padding(diameter * 0.085)

            // الزر البنفسجي (محفور)
            Circle()
                .fill(Theme.orb.shadow(.inner(color: .black.opacity(0.45), radius: diameter * 0.03)))
                .padding(diameter * 0.115)
                .scaleEffect(isPaused ? 0.96 : 1)
            Image(systemName: isPaused ? "mic.slash.fill" : "mic.fill")
                .font(.system(size: diameter * 0.33))
                .foregroundStyle(Theme.paper)
                .contentTransition(.symbolEffect(.replace))
        }
        .frame(width: diameter, height: diameter)
        .background {
            // الموجات الأصلية لما يسمع
            ZStack {
                if isListening { MicPulse().transition(.opacity) }
            }
            .animation(.easeInOut(duration: 0.6), value: isListening)
        }
        .animation(.easeInOut(duration: 0.3), value: isPaused)
    }
}
