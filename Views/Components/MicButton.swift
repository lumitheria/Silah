import SwiftUI

/// مايك الشاشة الرئيسية: رسمة بس (ما ينضغط)، نفس تصميم Sketch
struct MicButton: View {
    var size: CGFloat = 180

    var body: some View {
        ZStack {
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

            // 4️⃣ الدائرة البنفسجية + الظل الداخلي
            Circle()
                .fill(Color.silaPrimary
                    .shadow(.inner(color: .black.opacity(0.35), radius: 8, x: 0, y: 6)))
                .frame(width: size * 0.78, height: size * 0.78)

            // 🎤 الأيقونة
            Image(systemName: "mic.fill")
                .font(.system(size: size * 0.28, weight: .regular))
                .foregroundStyle(Color.silaBackground)
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    ZStack {
        Color.silaBackground.ignoresSafeArea()
        MicButton()
    }
}
