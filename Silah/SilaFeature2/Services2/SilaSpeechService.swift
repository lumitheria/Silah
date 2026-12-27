import Foundation
import Combine
@preconcurrency import Speech
@preconcurrency import AVFoundation

// One microphone tap; send each captured buffer to the active requests.
private final class SilaAudioFanout: @unchecked Sendable {
    private let lock = NSLock()
    private var requests: [String: SFSpeechAudioBufferRecognitionRequest]

    init(_ requests: [String: SFSpeechAudioBufferRecognitionRequest]) {
        self.requests = requests
    }

    func append(_ buffer: AVAudioPCMBuffer) {
        lock.lock()
        defer { lock.unlock() }
        for request in requests.values {
            request.append(buffer)
        }
    }

    func end(_ language: String) {
        lock.lock()
        let request = requests.removeValue(forKey: language)
        lock.unlock()
        request?.endAudio()
    }

    func endAll() {
        lock.lock()
        let active = Array(requests.values)
        requests.removeAll()
        lock.unlock()
        for request in active { request.endAudio() }
    }
}

@MainActor
final class SilaSpeechService: ObservableObject {
    @Published private(set) var isListening = false
    @Published private(set) var isBusy = false
    @Published private(set) var transcript = ""
    @Published private(set) var englishTranscript = ""
    @Published private(set) var status = "Ready"
    @Published private(set) var nameDetected = false

    private var audioEngine = AVAudioEngine()
    private var recognizers: [String: SFSpeechRecognizer] = [:]
    private var tasks: [String: SFSpeechRecognitionTask] = [:]
    private var fanout: SilaAudioFanout?
    private var tapInstalled = false
    private var audioSessionActive = false
    private var sessionID = UUID()
    private var targets: [String] = []
    private var stopping = false

    // Existing name recognition uses its original defaults.
    func start(
        name: String,
        aliases: [String],
        language: String = "ar-SA",
        allowNetworkRecognition: Bool = false,
        bilingualNumbers: Bool = false
    ) async {
        guard !isListening, !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        transcript = ""
        englishTranscript = ""
        nameDetected = false
        stopping = false
        targets = [name] + aliases
        status = "Checking permissions..."

        let authorization = await withCheckedContinuation {
            (continuation: CheckedContinuation<SFSpeechRecognizerAuthorizationStatus, Never>) in
            SFSpeechRecognizer.requestAuthorization { @Sendable result in
                continuation.resume(returning: result)
            }
        }
        guard authorization == .authorized else {
            status = "Speech recognition permission denied"
            return
        }
        guard await AVAudioApplication.requestRecordPermission() else {
            status = "Microphone permission denied"
            return
        }

        let languages = bilingualNumbers && language != "en-US"
            ? [language, "en-US"] : [language]
        recognizers.removeAll()
        var requests: [String: SFSpeechAudioBufferRecognitionRequest] = [:]
        var unavailable: [String] = []

        for locale in languages {
            guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: locale)),
                  recognizer.isAvailable,
                  allowNetworkRecognition || recognizer.supportsOnDeviceRecognition else {
                unavailable.append(locale)
                print("Sila speech unavailable:", locale)
                continue
            }
            print("Sila speech locale:", recognizer.locale.identifier,
                  "on-device:", recognizer.supportsOnDeviceRecognition)
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.requiresOnDeviceRecognition = !allowNetworkRecognition
            // Keep the original hints for names. For numbers, let speech
            // recognition transcribe naturally, rather than favoring the target.
            if !bilingualNumbers {
                let hints = locale.lowercased().hasPrefix("ar") ? [name] : targets
                request.contextualStrings = Array(hints.filter {
                    !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                }.prefix(100))
            }
            recognizers[locale] = recognizer
            requests[locale] = request
        }

        guard !requests.isEmpty else {
            status = "Speech recognition unavailable on-device"
            recognizers.removeAll()
            return
        }

        let id = UUID()
        sessionID = id
        let audioFanout = SilaAudioFanout(requests)
        fanout = audioFanout

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .default, options: [])
            try session.setActive(true)
            audioSessionActive = true
            guard session.isInputAvailable else {
                finishSession(message: "No microphone input route available")
                return
            }
            audioEngine = AVAudioEngine()
            let input = audioEngine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                finishSession(message: "Microphone input unavailable")
                return
            }
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { @Sendable buffer, _ in
                audioFanout.append(buffer)
            }
            tapInstalled = true
            audioEngine.prepare()
            try audioEngine.start()
            if !audioEngine.isRunning {
                try? await Task.sleep(for: .milliseconds(200))
            }
            guard audioEngine.isRunning else {
                finishSession(message: "Microphone engine failed to start")
                return
            }
            isListening = true
            status = unavailable.isEmpty
                ? "Listening (\(languages.joined(separator: ", ")))"
                : "Listening; unavailable: \(unavailable.joined(separator: ", "))"
            print("Sila speech:", status)

            for locale in languages {
                guard let recognizer = recognizers[locale],
                      let request = requests[locale] else { continue }
                let secondary = locale != language
                tasks[locale] = recognizer.recognitionTask(with: request) { @Sendable [weak self] result, error in
                    let text = result?.bestTranscription.formattedString
                    let final = result?.isFinal ?? false
                    let errorMessage = error?.localizedDescription
                    Task { @MainActor [weak self] in
                        guard let self, self.sessionID == id,
                              self.tasks[locale] != nil else { return }
                        if let text, !text.isEmpty {
                            // Separate transcripts: never overwrite the Arabic
                            // hypothesis with the English hypothesis.
                            if secondary {
                                self.englishTranscript = text
                            } else {
                                self.transcript = text
                            }
                            self.updateNameDetection(in: text)
                        }
                        if final || errorMessage != nil {
                            self.finishLanguage(locale, message: errorMessage ?? "Stopped")
                        }
                    }
                }
            }
        } catch {
            finishSession(message: error.localizedDescription)
        }
    }

    // Finishing one recognizer must not cancel the other recognizer.
    private func finishLanguage(_ locale: String, message: String) {
        print("Sila speech stopped [\(locale)]:", message)
        let task = tasks.removeValue(forKey: locale)
        fanout?.end(locale)
        task?.cancel()
        recognizers.removeValue(forKey: locale)
        if tasks.isEmpty {
            finishSession(message: stopping ? "Stopped" : message)
        } else if !stopping {
            status = "Listening (\(tasks.keys.sorted().joined(separator: ", "))); \(locale) stopped: \(message)"
            print("Sila speech:", status)
        }
    }

    func stop() async {
        guard isListening, !isBusy else { return }
        isBusy = true
        stopping = true
        defer { isBusy = false }
        status = "Stopping..."
        let id = sessionID
        endAudio()
        for task in tasks.values { task.finish() }
        for _ in 0..<15 {
            if sessionID != id { return }
            try? await Task.sleep(for: .milliseconds(100))
        }
        if sessionID == id { finishSession(message: "Stopped") }
    }

    private func endAudio() {
        audioEngine.stop()
        if tapInstalled {
            audioEngine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        fanout?.endAll()
        fanout = nil
    }

    private func finishSession(message: String) {
        sessionID = UUID()
        endAudio()
        let active = Array(tasks.values)
        tasks.removeAll()
        for task in active { task.cancel() }
        recognizers.removeAll()
        if audioSessionActive {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            audioSessionActive = false
        }
        isListening = false
        stopping = false
        status = message
        print("Sila speech session stopped:", message)
    }

    private func updateNameDetection(in text: String) {
        guard !nameDetected else { return }
        let bounded = " " + normalize(text) + " "
        nameDetected = targets.contains { candidate in
            let key = normalize(candidate)
            return !key.isEmpty && bounded.contains(" " + key + " ")
        }
    }

    private func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .lowercased()
    }
}
