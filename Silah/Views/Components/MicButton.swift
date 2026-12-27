import SwiftUI

/// زر المايك الكبير بالحلقتين
struct MicButton: View {
    let action: () -> Void
    var isEnabled: Bool = true

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle().fill(Color.silaRing).frame(width: 220, height: 220)
                Circle().fill(Color.silaSoft).frame(width: 196, height: 196)
                Circle().fill(Color.silaPrimary).frame(width: 170, height: 170)
                Image(systemName: "mic")
                    .font(.system(size: 64, weight: .regular))
                    .foregroundStyle(.white)
            }
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.6)
        .disabled(!isEnabled)
        .accessibilityLabel("ابدأ الاستماع")
    }
}
