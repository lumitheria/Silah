import SwiftUI

/// ⌚ شاشة الساعة 1: جاري الاستماع (المايك ينبض ويتحكم بالجوال)
struct WatchListeningView: View {
    var isListening: Bool = true        // 🎙️ الجوال يسمع ولا موقوف؟ (يجي من مخ الساعة)
    var onToggle: () -> Void = {}       // لما تضغطين المايك

    var body: some View {
        VStack(spacing: 4) {
            Spacer(minLength: 0)

            // 🎤 نفس زر النبض حق الجوال، بس أصغر
            // اضغطيه: يوقف ⏸️ ويكمّل ▶️ الاستماع في الجوال
            PulsingMicButton(isListening: isListening, action: onToggle, size: 96)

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
