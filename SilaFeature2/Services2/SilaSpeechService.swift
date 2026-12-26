import Foundation
import Combine

@preconcurrency import Speech
@preconcurrency import AVFoundation

@MainActor
final class SilaSpeechService: ObservableObject {

    // MARK: - States

    @Published private(set) var isListening = false
    @Published private(set) var isBusy = false
    @Published private(set) var transcript = ""
    @Published private(set) var status = "Ready"
    @Published private(set) var nameDetected = false

    // MARK: - Speech Objects

    private var audioEngine = AVAudioEngine()

    private var recognizer: SFSpeechRecognizer?

    private var request: SFSpeechAudioBufferRecognitionRequest?

    private var recognitionTask: SFSpeechRecognitionTask?

    private var tapInstalled = false
    private var audioSessionActive = false

    private var sessionID = UUID()

    private var targets: [String] = []

    // MARK: - Start Listening

    func start(
        name: String,
        aliases: [String],
        language: String = "ar-SA",
        allowNetworkRecognition: Bool = false
    ) async {

        guard !isListening, !isBusy else { return }

        isBusy = true

        defer { isBusy = false }

        transcript = ""
        nameDetected = false

        targets = [name] + aliases

        status = "Checking permissions..."

        // MARK: - Permissions

        let authorization = await withCheckedContinuation {

            (continuation: CheckedContinuation<
                SFSpeechRecognizerAuthorizationStatus,
                Never
            >) in

            SFSpeechRecognizer.requestAuthorization {

                @Sendable result in

                continuation.resume(returning: result)
            }
        }

        guard authorization == .authorized else {

            status = "Speech recognition permission denied"

            return
        }

        guard await AVAudioApplication.requestRecordPermission()
        else {

            status = "Microphone permission denied"

            return
        }

        // MARK: - Recognizer

        guard let speechRecognizer = SFSpeechRecognizer(
            locale: Locale(identifier: language)
        ) else {

            status = "Language not supported"

            return
        }

        print("Speech locale:", speechRecognizer.locale.identifier)

        print(
            "On-device support:",
            speechRecognizer.supportsOnDeviceRecognition
        )

        print(
            "Recognizer available:",
            speechRecognizer.isAvailable
        )

        guard speechRecognizer.isAvailable else {

            status = "Speech recognition unavailable"

            return
        }

        if !allowNetworkRecognition &&
            !speechRecognizer.supportsOnDeviceRecognition {

            status = "On-device recognition unsupported"

            return
        }

        recognizer = speechRecognizer

        let id = UUID()

        sessionID = id

        do {

            // MARK: - Configure Audio Session

            let session = AVAudioSession.sharedInstance()

            try session.setCategory(
                .record,
                mode: .default,
                options: []
            )

            try session.setActive(true)

            audioSessionActive = true

            print(
                "Microphone input available:",
                session.isInputAvailable
            )

            print(
                "Input route:",
                session.currentRoute.inputs.map {
                    $0.portType.rawValue
                }
            )

            guard session.isInputAvailable else {

                finishSession(
                    message: "No microphone input route available"
                )

                return
            }

            // NEW: Create fresh audio engine

            audioEngine = AVAudioEngine()

            // MARK: - Recognition Request

            let audioRequest =
                SFSpeechAudioBufferRecognitionRequest()

            audioRequest.shouldReportPartialResults = true

            audioRequest.requiresOnDeviceRecognition =
                !allowNetworkRecognition

            let hints = language.lowercased().hasPrefix("ar")

                ? [name]

                : [name] + aliases

            audioRequest.contextualStrings = Array(
                hints.filter {
                    !$0.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ).isEmpty
                }
                .prefix(100)
            )

            request = audioRequest

            // MARK: - Microphone Input

            let inputNode = audioEngine.inputNode

            let format = inputNode.outputFormat(forBus: 0)

            guard format.sampleRate > 0,
                  format.channelCount > 0 else {

                finishSession(
                    message: "Microphone input unavailable"
                )

                return
            }

            inputNode.installTap(

                onBus: 0,

                bufferSize: 1024,

                format: format

            ) { @Sendable buffer, _ in

                audioRequest.append(buffer)
            }

            tapInstalled = true

            // MARK: - Start Microphone FIRST

            audioEngine.prepare()

            try audioEngine.start()

            if !audioEngine.isRunning {

                try? await Task.sleep(
                    for: .milliseconds(200)
                )
            }

            print(
                "Microphone running:",
                audioEngine.isRunning
            )

            guard audioEngine.isRunning else {

                finishSession(
                    message: "Microphone engine failed to start"
                )

                return
            }

            isListening = true

            status = allowNetworkRecognition

                ? "Listening (network allowed)"

                : "Listening (on-device)"

            // MARK: - Start Speech Recognition

            recognitionTask = speechRecognizer.recognitionTask(

                with: audioRequest

            ) { @Sendable [weak self] result, error in

                let text = result?
                    .bestTranscription
                    .formattedString

                let final = result?.isFinal ?? false

                let errorMessage = error?.localizedDescription

                Task { @MainActor [weak self] in

                    guard let self,

                          self.sessionID == id else {

                        return
                    }

                    if let text, !text.isEmpty {

                        self.transcript = text

                        self.updateNameDetection(in: text)
                    }

                    if final {

                        self.finishSession(
                            message: "Stopped"
                        )

                    } else if let errorMessage {

                        self.finishSession(
                            message: errorMessage
                        )
                    }
                }
            }

        } catch {

            finishSession(
                message: error.localizedDescription
            )
        }
    }

    // MARK: - Stop Listening

    func stop() async {

        guard isListening, !isBusy else { return }

        isBusy = true

        defer { isBusy = false }

        status = "Stopping..."

        let id = sessionID

        endAudio()

        recognitionTask?.finish()

        for _ in 0..<15 {

            if sessionID != id { return }

            try? await Task.sleep(
                for: .milliseconds(100)
            )
        }

        if sessionID == id {

            finishSession(message: "Stopped")
        }
    }

    // MARK: - Audio Cleanup

    private func endAudio() {

        audioEngine.stop()

        if tapInstalled {

            audioEngine.inputNode.removeTap(onBus: 0)

            tapInstalled = false
        }

        request?.endAudio()

        request = nil
    }

    private func finishSession(message: String) {

        print("Speech stopped:", message)

        sessionID = UUID()

        endAudio()

        recognitionTask?.cancel()

        recognitionTask = nil

        recognizer = nil

        if audioSessionActive {

            try? AVAudioSession.sharedInstance().setActive(

                false,

                options: .notifyOthersOnDeactivation
            )

            audioSessionActive = false
        }

        isListening = false

        status = message
    }

    // MARK: - Name Detection

    private func updateNameDetection(in text: String) {

        guard !nameDetected else { return }

        let bounded = " " + normalize(text) + " "

        nameDetected = targets.contains { candidate in

            let key = normalize(candidate)

            return !key.isEmpty &&
                bounded.contains(" " + key + " ")
        }
    }

    // MARK: - Normalization

    private func normalize(_ text: String) -> String {

        text

            .folding(
                options: [
                    .caseInsensitive,
                    .diacriticInsensitive
                ],
                locale: nil
            )

            .components(
                separatedBy: CharacterSet.alphanumerics.inverted
            )

            .filter { !$0.isEmpty }

            .joined(separator: " ")

            .lowercased()
    }
}
