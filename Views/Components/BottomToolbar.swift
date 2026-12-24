import SwiftUI

/// الكبسولة اللي تحت: الإعدادات والعبارات الجاهزة
struct BottomToolbar: View {
    var onSettings: () -> Void = {}
    var onMessages: () -> Void = {}

    var body: some View {
        HStack(spacing: 28) {
            Button(action: onMessages) {
                Image(systemName: "text.bubble.fill")
            }
            .accessibilityLabel("العبارات الجاهزة")

            Button(action: onSettings) {
                Image(systemName: "gearshape.fill")
            }
            .accessibilityLabel("الإعدادات")
        }
        .font(.title2)
        .foregroundStyle(Color.silaPrimary)
        .padding(.horizontal, 22)
        .frame(height: 56)
        .background(.ultraThinMaterial, in: Capsule())
    }
}
