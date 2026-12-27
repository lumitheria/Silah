import SwiftUI

struct BottomToolbar: View {
    var onSettings: (() -> Void)? = nil
    var onMessages: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 4) {
            Button { onSettings?() } label: {
                Image(systemName: "gearshape.fill").frame(width: 44, height: 44)
            }
            .disabled(onSettings == nil)
            .accessibilityLabel("الإعدادات")

            Button { onMessages?() } label: {
                Image(systemName: "square.grid.2x2.fill").frame(width: 44, height: 44)
            }
            .disabled(onMessages == nil)
            .accessibilityLabel("البطاقات")
        }
        .buttonStyle(.plain)
        .font(.system(size: 20, weight: .semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 7)
        .padding(.vertical, 2)
        .background(Color(red: 0.24, green: 0.26, blue: 0.33), in: Capsule())
        .overlay { Capsule().strokeBorder(.white.opacity(0.14), lineWidth: 1) }
        .environment(\.layoutDirection, .leftToRight)
    }
}
