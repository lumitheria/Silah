import SwiftUI

struct ContentView: View {
    @State private var flow = WatchFlowViewModel.shared

    var body: some View {
        NavigationStack {
            if flow.showDisconnected {
                // 📵 الجوال ابتعد أو انقطع
                WatchDisconnectedView(onDismiss: { flow.dismissDisconnected() })
            } else {
                switch flow.screen {
                case .waiting:
                    // ⏳ الجوال ما بدأ يسمع
                    WatchMessageView(icon: "iphone", text: "افتح صِلة في جوالك\nوابدأ الاستماع")
                case .listening, .paused:
                    // 🎙️ المايك: يوقف ويكمّل الاستماع في الجوال
                    WatchListeningView(isListening: flow.screen == .listening,
                                       onToggle: { flow.toggleMic() })
                case .turn:
                    // 🎫 جاء دورك
                    WatchTurnView(number: flow.ticket.isEmpty ? "دورك" : flow.ticket,
                                  onDone: { flow.done() },
                                  onRelisten: { flow.relisten() })
                }
            }
        }
    }
}

/// شاشة بسيطة: أيقونة + نص
private struct WatchMessageView: View {
    let icon: String
    let text: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 30))
                .foregroundStyle(Color.silaSoft)
            Text(text)
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
    }
}

#Preview {
    ContentView()
}
