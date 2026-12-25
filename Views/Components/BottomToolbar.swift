import SwiftUI

/// الكبسولة اللي تحت: الإعدادات والخدمات (زجاج سائل مثل Sketch)
struct BottomToolbar: View {
    var onSettings: () -> Void = {}
    var onServices: () -> Void = {}

    var body: some View {
        HStack(spacing: 12) {
            // ▦ الخدمات: تجي يمين لأن التطبيق عربي
            Button(action: onServices) {
                Image(systemName: "square.grid.2x2.fill")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("الخدمات")

            // ⚙️ الإعدادات: تجي يسار
            Button(action: onSettings) {
                Image(systemName: "gearshape.fill")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("الإعدادات")
        }
        .buttonStyle(.plain)
        .font(.system(size: 20, weight: .regular))
        .foregroundStyle(.black)
        .padding(.horizontal, 8)
        .frame(height: 48)
        .liquidGlassCapsule()
    }
}

// 🫧 الزجاج السائل
private extension View {
    @ViewBuilder
    func liquidGlassCapsule() -> some View {
        if #available(iOS 26.0, *) {
            // زجاج Apple الحقيقي: يتفاعل ويلمع لما تضغطين
            self.glassEffect(.regular.interactive(), in: Capsule())
        } else {
            // للأجهزة القديمة: زجاج ضبابي عادي
            self.background(.ultraThinMaterial, in: Capsule())
        }
    }
}

#Preview {
    ZStack {
        Color.silaBackground.ignoresSafeArea()
        BottomToolbar()
    }
    .environment(\.layoutDirection, .rightToLeft)
}
