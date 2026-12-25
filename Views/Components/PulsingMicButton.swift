import SwiftUI

/// زر المايك الكبير: نفس تصميم Sketch، ولما يسمع تطلع منه موجات نبض
struct PulsingMicButton: View {
    let isListening: Bool
    let action: () -> Void
    var size: CGFloat = 240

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

                // 1️⃣ الحلقة الخارجية + الظل الخارجي
                Circle()
                    .fill(Color.silaRing)
                    .frame(width: size, height: size)
                    .shadow(color: .black.opacity(0.18), radius: 10, x: 0, y: 4)

                // 2️⃣ الحلقة البنفسجية الفاتحة
                Circle()
                    .fill(Color.silaSoft)
                    .frame(width: size * 0.92, height: size * 0.92)

                // 3️⃣ الحلقة الرفيعة
                Circle()
                    .fill(Color.silaBorder)
                    .frame(width: size * 0.84, height: size * 0.84)

                // 4️⃣ الدائرة البنفسجية + الظل الداخلي (أغمق من فوق)
                Circle()
                    .fill(Color.silaPrimary
                        .shadow(.inner(color: .black.opacity(0.35), radius: 8, x: 0, y: 6)))
                    .frame(width: size * 0.78, height: size * 0.78)
                    .scaleEffect(isListening ? 1 : 0.96)
                    .animation(.easeInOut(duration: 0.3), value: isListening)

                // 🎤 الأيقونة
                Image(systemName: isListening ? "mic.fill" : "mic.slash.fill")
                    .font(.system(size: size * 0.28, weight: .regular))
                    .foregroundStyle(Color.silaBackground)
                    .contentTransition(.symbolEffect(.replace))
            }
            .frame(width: size * 1.4, height: size * 1.4)
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.impact, trigger: isListening)
        .accessibilityLabel(isListening ? "إيقاف الاستماع مؤقتًا" : "تشغيل الاستماع")
    }
}

#Preview {
    PulsingMicButton(isListening: false) {}
        .background(Color.silaBackground)
}
