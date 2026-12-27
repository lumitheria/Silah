import SwiftUI

/// The big microphone. Soft waves spread out from it while the app is listening,
/// and a line is drawn across it while listening is off.
struct MicOrb: View {
    var diameter: CGFloat
    var isListening = false
    var isPaused = false

    init(diameter: CGFloat, isListening: Bool = false, isPaused: Bool = false) {
        self.diameter = diameter
        self.isListening = isListening
        self.isPaused = isPaused
    }

    var body: some View {
        ZStack {
            Circle().fill(Theme.mint)
                .shadow(color: .black.opacity(0.2), radius: 4)
            Circle().fill(Theme.softFill).padding(diameter * 0.045)
            Circle().fill(Theme.lavender.opacity(0.6)).padding(diameter * 0.085)
            Circle()
                .fill(Theme.orb.shadow(.inner(color: .black.opacity(0.45), radius: diameter * 0.03)))
                .padding(diameter * 0.115)
                .scaleEffect(isPaused ? 0.96 : 1)
            Image(systemName: isPaused ? "mic.slash.fill" : "mic.fill")
                .font(.system(size: diameter * 0.33))
                .foregroundStyle(Theme.paper)
                .contentTransition(.symbolEffect(.replace))
        }
        .frame(width: diameter, height: diameter)
        .background {
            // The waves keep moving while they fade away, so they never stop suddenly.
            ZStack {
                if isListening { MicPulse().transition(.opacity) }
            }
            .animation(.easeInOut(duration: 0.6), value: isListening)
        }
        .animation(.easeInOut(duration: 0.3), value: isPaused)
    }
}
