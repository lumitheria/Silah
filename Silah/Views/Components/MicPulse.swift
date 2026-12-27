import SwiftUI

/// The soft waves of Hanen's PulsingMicButton: two light circles that grow behind the microphone and fade.
struct MicPulse: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init() {}

    var body: some View {
        if !reduceMotion {
            TimelineView(.animation(minimumInterval: 1 / 60)) { timeline in
                let time = timeline.date.timeIntervalSinceReferenceDate
                ZStack {
                    ForEach(0..<2, id: \.self) { index in
                        let phase = (time / 1.8 + Double(index) * 0.5).truncatingRemainder(dividingBy: 1)
                        Circle()
                            .fill(Theme.pulse)
                            .scaleEffect(1 + phase * 0.35)
                            .opacity((1 - phase) * 0.7)
                    }
                }
            }
            .accessibilityHidden(true)
        }
    }
}
