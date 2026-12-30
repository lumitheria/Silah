import SwiftUI
import WatchKit   // عشان نتحكم في اهتزاز وصوت الساعة

/// ⌚ شاشة الساعة 3: انقطع الاتصال بالجوال
struct WatchDisconnectedView: View {
    var onDismiss: () -> Void = {}             // زر «فهمت»
    private let warning = Color(hex: 0xF1D9B9) // ذهبي هادي للتحذير

    var body: some View {
        VStack(spacing: 6) {
            // 📵 الأيقونة: أكبر ومرفوعة لفوق وتنبض
            Image(systemName: "iphone.slash")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(warning)
                .symbolEffect(.pulse, options: .repeating)
                .frame(width: 66, height: 66)
                .background(Circle().fill(warning.opacity(0.14)))
                .overlay(Circle().stroke(warning.opacity(0.55), lineWidth: 1.5))
                .padding(.top, -12)     // يرفعها لفوق لحالها
                .padding(.bottom, 4)    // مسافة بينها وبين العنوان

            Text("انقطع الاتصال بالجوال")
                .font(.headline)
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

            Text("ما نقدر ننبهك الحين،\nقرّب الجوال منك")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 4)

            // 🔘 الزر الموحّد
            WatchGlassButton(title: "فهمت", action: onDismiss)
        }
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        // 📳🔊 أول ما تطلع الشاشة: نبّه 3 مرات
        .task { await alertUser() }
    }

    /// اهتزاز قوي + صوت، 3 مرات، بينهم ثانية
    private func alertUser() async {
        let device = WKInterfaceDevice.current()
        for _ in 0..<3 {
            guard !Task.isCancelled else { return }   // لو سكّرت الشاشة، نوقف
            device.play(.failure)
            try? await Task.sleep(for: .seconds(1))
        }
    }
}

#Preview {
    WatchDisconnectedView()
}
