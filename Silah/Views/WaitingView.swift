import SwiftUI

struct WaitingView: View {
    @Environment(QueueViewModel.self) private var queue

    private var isHeard: Bool { queue.phase == .heard }
    private var isPaused: Bool { queue.phase == .paused }

    var body: some View {
        FittingPage {
            Spacer(minLength: 64)
            // The original listening microphone component; no nested Button.
            PulsingMicButton(
                isListening: queue.phase == .listening && !queue.isInterrupted,
                action: toggle,
                size: 240,
                providesFeedback: false
            )
            .disabled(isHeard)
            .accessibilityLabel(isPaused ? Text("Resume listening") : Text("Pause listening"))
            VStack(spacing: 8) {
                if isHeard {
                    Text("We heard your call!")
                        .font(.title2.weight(.medium))
                        .foregroundStyle(Theme.text)
                } else if isPaused {
                    Text("Listening is off")
                        .font(.title2.weight(.medium))
                        .foregroundStyle(Theme.text)
                } else if queue.isInterrupted {
                    Label("Listening is paused", systemImage: "pause.circle")
                        .font(.title2.weight(.medium))
                        .foregroundStyle(Theme.text)
                    Text("Another app is using the microphone. We'll resume automatically.")
                        .foregroundStyle(Theme.secondaryText)
                } else {
                    Text("Listening for your call…")
                        .font(.title2.weight(.medium))
                        .foregroundStyle(Theme.text)
                }
                // VoiceOver skips this: the microphone would hear it as a call.
                HeardLabel(text: queue.ticketLabel, isHeard: isHeard)
                    .accessibilityHidden(true)
                if isHeard, let call = queue.displayedCall {
                    SilaDetectedText(call: call)
                        .accessibilityHidden(true)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 24)
            .padding(.top, 72)
            Spacer(minLength: 24)
            VStack(alignment: .leading, spacing: 12) {
                if isPaused {
                    Note(text: "Listening is off, so we won't alert you. Tap the microphone to continue.")
                    Button("Back to home") { queue.leave() }
                        .buttonStyle(.app(.soft))
                } else {
                    Note(text: "Don't keep watch. We're listening, and we'll alert you with the flash or vibration as soon as you're called.")
                    Button("Stop listening") { queue.pause() }
                        .buttonStyle(.app(.soft))
                        .disabled(isHeard)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
        .sensoryFeedback(.impact(weight: .heavy), trigger: isPaused) { _, _ in true }
    }

    private func toggle() {
        if isPaused { queue.unpause() } else { queue.pause() }
    }
}

/// The name or number being waited for. Gray while waiting; dark purple with a checkmark once heard.
private struct HeardLabel: View {
    var text: String
    var isHeard: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(text: String, isHeard: Bool) {
        self.text = text
        self.isHeard = isHeard
    }

    var body: some View {
        HStack(spacing: 10) {
            if isHeard {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 26))
            }
            Text(verbatim: text)
                .font(.largeTitle.weight(isHeard ? .heavy : .regular))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        // The light background keeps dark purple readable in dark mode too.
        .foregroundStyle(isHeard ? Theme.nightTop : Theme.secondaryText)
        .padding(.horizontal, 22)
        .padding(.vertical, 10)
        .background(isHeard ? Theme.lilacPaper : Color.clear, in: Capsule())
        .scaleEffect(isHeard && !reduceMotion ? 1.12 : 1)
        .animation(reduceMotion ? nil : .spring(duration: 0.4, bounce: 0.4), value: isHeard)
    }
}


// Shared between WaitingView and CalledView. Never show an unrelated transcript.
struct SilaDetectedText: View {
    var call: SilaDetectedCall

    private var highlighted: AttributedString {
        var match = AttributedString(call.matchedText)
        match.font = .body.bold()
        match.foregroundColor = Theme.nightTop
        match.backgroundColor = Theme.lilacPaper

        let remainder = call.continuation
        let separator = remainder.first.map {
            $0.isWhitespace || $0.isPunctuation ? "" : " "
        } ?? ""
        var rest = AttributedString(separator + remainder)
        rest.foregroundColor = Theme.text
        match.append(rest)
        return match
    }

    var body: some View {
        Text(highlighted)
            .font(.body)
            .multilineTextAlignment(.center)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .accessibilityLabel(Text(verbatim: call.transcript))
    }
}
