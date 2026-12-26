import SwiftUI

/// ⌚ شاشة الساعة 1: جاري الاستماع (المايك ينبض ويتفاعل)
struct WatchListeningView: View {
    @State private var isListening = true

    var body: some View {
        VStack(spacing: 4) {
            Spacer(minLength: 0)

            // 🎤 نفس زر النبض حق الجوال، بس أصغر
            // اضغطيه: يوقف ⏸️ ويكمّل ▶️
            PulsingMicButton(isListening: isListening, size: 96) {
                isListening.toggle()
            }

            Text(isListening ? "جاري الاستماع..." : "الاستماع متوقف")
                .font(.title3)
                .foregroundStyle(.white)
                .contentTransition(.opacity)
                .animation(.easeInOut, value: isListening)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .environment(\.layoutDirection, .rightToLeft)
    }
}

#Preview {
    WatchListeningView()
}
