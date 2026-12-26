import SwiftUI

struct SilaAnimatedLogo: View {

    var animated = false

    @State private var revealed = false

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    private var visible: Bool {

        !animated || revealed || reduceMotion
    }

    var body: some View {

        ZStack {

            // Outer Ear

            part("Ear_And_Ring_Outer", 90, 134)
                .offset(x: -22, y: 2)
                .opacity(visible ? 1 : 0)
                .animation(
                    revealAnimation(delay: 0),
                    value: visible
                )

            // Inner Fold

            part("Ear_Inner_Fold", 57, 46)
                .offset(x: -23, y: -26)
                .opacity(visible ? 1 : 0)
                .animation(
                    revealAnimation(delay: 0.18),
                    value: visible
                )

            // Ear Canal

            part("Ear_Canal_Curve", 52, 63)
                .offset(x: -8, y: 6)
                .opacity(visible ? 1 : 0)
                .animation(
                    revealAnimation(delay: 0.30),
                    value: visible
                )

            // Audio Waveform

            part("Audio_Waveform", 69, 40)
                .scaleEffect(
                    x: 1,
                    y: visible ? 1 : 0.4
                )
                .offset(
                    x: visible ? 48 : 100,
                    y: -6
                )
                .opacity(visible ? 1 : 0)
                .animation(
                    revealAnimation(delay: 0.45),
                    value: visible
                )

            // Top Right Signals

            part("Top_Right_Signal_Waves", 58, 57)
                .scaleEffect(visible ? 1 : 0.75)
                .offset(x: 53, y: -55)
                .opacity(visible ? 1 : 0)
                .animation(
                    revealAnimation(delay: 0.8),
                    value: visible
                )

            // Bottom Left Signals

            part("Bottom_Left_Signal_Waves", 50, 58)
                .scaleEffect(visible ? 1 : 0.75)
                .offset(x: -61, y: 54)
                .opacity(visible ? 1 : 0)
                .animation(
                    revealAnimation(delay: 0.8),
                    value: visible
                )
        }

        .frame(width: 180, height: 180)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)

        .onAppear {

            revealed = true
        }
    }

    // MARK: - Image Part

    private func part(
        _ name: String,
        _ width: CGFloat,
        _ height: CGFloat
    ) -> some View {

        Image(name)
            .resizable()
            .scaledToFit()
            .frame(width: width, height: height)
    }

    // MARK: - Animation

    private func revealAnimation(
        delay: Double
    ) -> Animation? {

        guard animated, !reduceMotion else {
            return nil
        }

        return .easeOut(duration: 0.4)
            .delay(delay)
    }
}

#Preview {

    SilaAnimatedLogo(animated: true)
}
