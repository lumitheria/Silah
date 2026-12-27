import SwiftUI

struct StillHereView: View {
    @Environment(QueueViewModel.self) private var queue
    @AccessibilityFocusState private var isQuestionFocused: Bool

    var body: some View {
        ZStack {
            PageBackground()
            ScrollView {
                VStack(spacing: 20) {
                    countdown
                    Text("Are you still here?")
                        .font(.title2.weight(.medium))
                        .foregroundStyle(Theme.text)
                        .accessibilityAddTraits(.isHeader)
                        .accessibilityFocused($isQuestionFocused)
                    Label {
                        Text("A long time has passed without a call. We'll keep listening unless you stop.")
                            .foregroundStyle(Theme.secondaryText)
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(Theme.warning)
                    }
                    .font(.footnote)
                    .padding(.top, 12)
                    VStack(spacing: 18) {
                        Button("Yes, keep listening") { queue.keepListening() }
                            .buttonStyle(.app(.soft))
                        Button("Stop") { queue.pause() }
                            .buttonStyle(.app(.outline))
                    }
                    .padding(.horizontal, 20)
                }
                .multilineTextAlignment(.center)
                .padding(24)
                .frame(maxWidth: .infinity)
                .glass(in: RoundedRectangle(cornerRadius: 16))
                .padding(24)
            }
            .defaultScrollAnchor(.center)
            .scrollBounceBehavior(.basedOnSize)
        }
        .onAppear { isQuestionFocused = true }
    }

    private var countdown: some View {
        let progress = Double(queue.secondsLeft) / Double(max(queue.answerTime, 1))
        return ZStack {
            Circle().stroke(Theme.lavender.opacity(0.7), lineWidth: 6)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Theme.brand, lineWidth: 6)
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.3), value: progress)
            Text(verbatim: "\(queue.secondsLeft)")
                .font(.largeTitle)
                .monospacedDigit()
                .minimumScaleFactor(0.4)
                .lineLimit(1)
                .foregroundStyle(Theme.text)
                .padding(12)
        }
        .frame(width: 92, height: 92)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(queue.secondsLeft) seconds left"))
        .accessibilityAddTraits(.updatesFrequently)
    }
}
