import SwiftUI

/// 🫧 زر الساعة الموحّد: زجاج سائل، نفس حجم زر «تم»
struct WatchGlassButton: View {
    let title: String
    var tint: Color? = .silaPrimary   // بنفسجي، أو nil = زجاج رمادي
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)                .foregroundStyle(.white)
                .lineLimit(1)
                .padding(.horizontal, 14)
                .frame(minWidth: 70, minHeight: 28)
            .frame(minWidth: 96, minHeight: 38)        }
        .buttonStyle(.plain)
        .glassEffect(glass, in: Capsule())
    }

    private var glass: Glass {
        if let tint {
            return .regular.tint(tint).interactive()
        } else {
            return .regular.interactive()
        }
    }
}

#Preview {
    VStack(spacing: 8) {
        WatchGlassButton(title: "تم") {}
        WatchGlassButton(title: "كمّل الاستماع") {}
        WatchGlassButton(title: "وقّف", tint: nil) {}
    }
}
