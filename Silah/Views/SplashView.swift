import SwiftUI

struct SplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 24) {
            EarLogo(isAnimating: !reduceMotion)
                .frame(maxWidth: 230)
            Text("Silah… don't keep watch, we're listening for you")
                .font(.headline)
                .foregroundStyle(Theme.brand)
                .multilineTextAlignment(.center)
        }
        .padding(32)
    }
}
