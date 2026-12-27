import SwiftUI
import Foundation

struct SilaListeningOrb: View {

    let isListening: Bool

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    private let violet = Color(
        red: 86.0 / 255,
        green: 66.0 / 255,
        blue: 130.0 / 255
    )

    private let peach = Color(
        red: 238.0 / 255,
        green: 222.0 / 255,
        blue: 201.0 / 255
    )

    private let heights: [CGFloat] = [43, 76, 54, 32, 46, 80, 55, 32]

    var body: some View {

        TimelineView(
            .animation(
                minimumInterval: 1.0 / 30.0,
                paused: !isListening || reduceMotion
            )
        ) { timeline in

            let time = timeline.date.timeIntervalSinceReferenceDate
            let pulse = (sin(time * 2 * .pi / 2.4) + 1) / 2

            ZStack {

                // Outer rings remain unchanged in both states.

                Circle()
                    .fill(Color(red: 0.87, green: 0.92, blue: 0.92))
                    .shadow(color: .black.opacity(0.20), radius: 8)

                Circle()
                    .fill(Color(red: 0.84, green: 0.83, blue: 0.90))
                    .padding(9)

                Circle()
                    .fill(Color(red: 0.77, green: 0.76, blue: 0.85))
                    .padding(18)

                // Idle violet center.

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                violet,
                                violet,
                                Color(red: 0.25, green: 0.19, blue: 0.39)
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: 101
                        )
                    )
                    .padding(28)

                Image(systemName: "mic.fill")
                    .font(.system(size: 94))
                    .foregroundStyle(.white)
                    .opacity(isListening ? 0 : 1)
                    .scaleEffect(isListening ? 0.92 : 1)

                // Listening: white center and animated colored waves.

                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                .white,
                                .white,
                                Color(red: 0.84, green: 0.85, blue: 0.87)
                            ],
                            center: .center,
                            startRadius: 70,
                            endRadius: 100
                        )
                    )
                    .padding(28)
                    .opacity(isListening ? 1 : 0)

                HStack(spacing: 9) {

                    ForEach(heights.indices, id: \.self) { index in

                        let movement = isListening && !reduceMotion
                            ? 0.80 + 0.20 * sin(time * 4.6 + Double(index) * 0.82)
                            : 1

                        Capsule()
                            .fill(index == 1 || index == 5 ? peach : violet)
                            .frame(
                                width: 9,
                                height: heights[index] * CGFloat(movement)
                            )
                    }
                }
                .frame(height: 86)
                .opacity(isListening ? 1 : 0)
                .scaleEffect(isListening ? 1 : 0.85)
                .accessibilityHidden(true)
            }
            .frame(width: 254, height: 254)
            .scaleEffect(
                CGFloat(1.10) * (
                    isListening && !reduceMotion
                    ? CGFloat(1 + pulse * 0.025)
                    : 1
                )
            )
            .animation(
                reduceMotion ? nil : .easeInOut(duration: 0.35),
                value: isListening
            )
        }
        .frame(width: 300, height: 300)
    }
}
