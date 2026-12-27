import Foundation
import Combine

@MainActor
final class ListeningViewModel: ObservableObject {
    let target: String
    let sessionKind: WaitType

    @Published private(set) var isListening = false
    @Published private(set) var isBusy = false
    @Published private(set) var status = "Ready"
    @Published private(set) var hasDetected = false
    @Published private(set) var heardTarget = ""
    @Published private(set) var heardContinuation = ""

    private let speech = SilaSpeechService()
    private let managesAlertsExternally: Bool
    private let notifier = SilaCallNotifier()
    private var subscriptions = Set<AnyCancellable>()
    private var startTask: Task<Void, Never>?
    private var stopTask: Task<Void, Never>?
    private var numberCheckTask: Task<Void, Never>?
    private var englishNumberCheckTask: Task<Void, Never>?
    private var matchedInEnglish: Bool?
    private var wantsListening = false
    private var acceptingTranscript = false
    private var sessionTargets: [String] = []

    init(target: String, waitType: WaitType = .name, managesAlertsExternally: Bool = false) {
        self.target = target
        self.sessionKind = waitType
        self.managesAlertsExternally = managesAlertsExternally

        // SilaSpeechService publishes its states on MainActor.
        speech.$isListening.sink { [weak self] in self?.isListening = $0 }
            .store(in: &subscriptions)
        speech.$status.sink { [weak self] in self?.status = $0 }
            .store(in: &subscriptions)
        speech.$transcript.sink { [weak self] in self?.receiveTranscript($0, isEnglish: false) }
            .store(in: &subscriptions)
        speech.$englishTranscript.sink { [weak self] in self?.receiveTranscript($0, isEnglish: true) }
            .store(in: &subscriptions)
    }

    var detectedCall: SilaDetectedCall? {
        guard hasDetected else { return nil }
        return SilaDetectedCall(
            kind: sessionKind == .name ? .name : .number,
            expectedValue: target,
            matchedText: heardTarget,
            continuation: heardContinuation
        )
    }

    func start() {
        guard !isBusy, !speech.isListening, !target.isEmpty else { return }
        wantsListening = true
        isBusy = true
        cancelNumberChecks()
        matchedInEnglish = nil
        acceptingTranscript = false
        hasDetected = false
        heardTarget = ""
        heardContinuation = ""

        startTask = Task { [weak self] in
            guard let self else { return }
            defer {
                self.startTask = nil
                self.isBusy = false
            }

            await self.notifier.prepare()
            guard self.wantsListening else { return }

            let aliases: [String]
            if self.sessionKind == .name {
                aliases = SilaNameMatcher.aliases(for: self.target)
            } else {
                aliases = self.numberAliases(
                    for: self.canonicalDigits(self.target) ?? self.target
                )
            }
            self.sessionTargets = [self.target] + aliases
            self.acceptingTranscript = true

            await self.speech.start(
                name: self.target,
                aliases: aliases,
                language: "ar-SA",
                allowNetworkRecognition: false,
                bilingualNumbers: self.sessionKind == .number
            )

            // If the screen was closed while permission/startup was pending,
            // do not leave the microphone running behind another screen.
            if !self.wantsListening {
                self.acceptingTranscript = false
                if self.speech.isListening { await self.speech.stop() }
            } else if !self.speech.isListening {
                self.acceptingTranscript = false
            }
        }
    }

    func toggle() {
        guard !isBusy else { return }
        if isListening {
            Task { await stopAndWait() }
        } else {
            start()
        }
    }

    func stop() {
        wantsListening = false
        acceptingTranscript = false
        cancelNumberChecks()
        cancelAlerts()
        Task { await stopAndWait() }
    }

    func stopAndWait(captureFinalTranscript: Bool = false) async {
        wantsListening = false
        // Only an already matched call can accept the recognizer's final revision.
        acceptingTranscript = captureFinalTranscript && hasDetected && acceptingTranscript
        cancelNumberChecks()
        cancelAlerts()

        if let startTask { await startTask.value }
        if let stopTask {
            await stopTask.value
            return
        }
        guard speech.isListening else {
            acceptingTranscript = false
            return
        }

        isBusy = true
        let task = Task { [weak self] in
            guard let self else { return }
            await self.speech.stop()
            self.acceptingTranscript = false
            self.isBusy = false
            self.stopTask = nil
        }
        stopTask = task
        await task.value
    }

    func cancelAlerts() {
        notifier.cancelAlerts()
    }

    // MARK: - Detection
    private func cancelNumberChecks() {
        numberCheckTask?.cancel()
        englishNumberCheckTask?.cancel()
        numberCheckTask = nil
        englishNumberCheckTask = nil
    }

    private func receiveTranscript(_ text: String, isEnglish: Bool) {
        guard acceptingTranscript,
              !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        // Arabic speech is still used for names in either input script.
        guard !isEnglish || sessionKind == .number else { return }
        if let matchedInEnglish, matchedInEnglish != isEnglish { return }

        // Debounce each recognizer independently: fifty-eight must never
        // trigger an alert for five or eight before the hypothesis settles.
        if sessionKind == .number && !hasDetected {
            if isEnglish { englishNumberCheckTask?.cancel() }
            else { numberCheckTask?.cancel() }
            let task = Task { @MainActor [weak self] in
                do {
                    try await Task.sleep(for: .milliseconds(800))
                } catch { return }
                guard let self, self.acceptingTranscript, !self.hasDetected else { return }
                let latest = isEnglish ? self.speech.englishTranscript : self.speech.transcript
                guard latest == text else { return }
                self.checkCall(in: text, isEnglish: isEnglish)
            }
            if isEnglish { englishNumberCheckTask = task }
            else { numberCheckTask = task }
        } else {
            checkCall(in: text, isEnglish: isEnglish)
        }
    }

    private func checkCall(in text: String, isEnglish: Bool) {
        guard acceptingTranscript, let match = matchedRange(in: text) else { return }
        if let matchedInEnglish, matchedInEnglish != isEnglish { return }

        let first = !hasDetected
        let target = String(text[match])
        let continuation = String(text[match.upperBound...])

        // Keep the actual recognizer text. Presentation is handled by QueueViewModel.
        // A shorter ASR revision must not erase an already captured continuation.
        if first {
            matchedInEnglish = isEnglish
            cancelNumberChecks()
            heardTarget = target
            heardContinuation = continuation
            hasDetected = true
            notifier.notifyCall(playsAlert: !managesAlertsExternally)
        } else if !continuation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    || heardContinuation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            heardTarget = target
            heardContinuation = continuation
        }
    }

    private func canonicalDigits(_ value: String) -> String? {
        var result = ""
        for char in value {
            guard let digit = char.wholeNumberValue, (0...9).contains(digit),
                  char.unicodeScalars.allSatisfy({ CharacterSet.decimalDigits.contains($0) })
            else { return nil }
            result += String(digit)
        }
        guard !result.isEmpty else { return nil }
        let stripped = result.drop(while: { $0 == "0" })
        return stripped.isEmpty ? "0" : String(stripped)
    }

    private func numberAliases(for value: String) -> [String] {
        guard let n = Int(value) else { return [] }
        let formatter = NumberFormatter()
        formatter.numberStyle = .spellOut

        formatter.locale = Locale(identifier: "ar_SA")
        let arabic = formatter.string(from: NSNumber(value: n)) ?? ""
        formatter.locale = Locale(identifier: "en_US")
        let english = formatter.string(from: NSNumber(value: n)) ?? ""

        var colloquial = arabic
        let tens = ["عشرون", "ثلاثون", "أربعون", "خمسون", "ستون",
                    "سبعون", "ثمانون", "تسعون"]
        for word in tens {
            colloquial = colloquial.replacingOccurrences(
                of: word, with: String(word.dropLast(2)) + "ين"
            )
        }
        var aliases = [arabic, colloquial, english].filter { !$0.isEmpty }
        if n == 2 { aliases += ["اثنين", "ثنين"] }
        return Array(Set(aliases))
    }

    // Avoid matching one component of a longer spoken number.
    private func isNumberComponent(_ word: String) -> Bool {
        if canonicalDigits(word) != nil { return true }
        let words = [
            "صفر", "واحد", "واحدة", "اثنان", "اثنين", "اثنتان", "اثنتين", "ثنين",
            "ثلاثة", "ثلاث", "أربعة", "أربع", "خمسة", "خمس", "ستة", "ست",
            "سبعة", "سبع", "ثمانية", "ثمان", "تسعة", "تسع", "عشرة", "عشر",
            "عشرون", "عشرين", "ثلاثون", "ثلاثين", "أربعون", "أربعين",
            "خمسون", "خمسين", "ستون", "ستين", "سبعون", "سبعين",
            "ثمانون", "ثمانين", "تسعون", "تسعين", "مئة", "مائة", "مية",
            "مئتان", "مئتين", "ألف", "ألفان", "ألفين", "آلاف",
            "zero", "one", "two", "three", "four", "five", "six", "seven",
            "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen",
            "fifteen", "sixteen", "seventeen", "eighteen", "nineteen", "twenty",
            "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety",
            "hundred", "thousand"
        ]
        let components = Set(words.map { normalize($0) })
        if components.contains(word) { return true }
        if word.hasPrefix("و") {
            return components.contains(String(word.dropFirst()))
        }
        return false
    }

    private func matchingToken(_ word: String) -> String {
        if sessionKind == .number, let value = canonicalDigits(word) {
            return value
        }
        return normalize(word)
    }

    // Match complete normalized tokens, but keep the ranges of the
    // ORIGINAL transcript so only the spoken name/number is highlighted.
    private func matchedRange(in text: String) -> Range<String.Index>? {
        guard let regex = try? NSRegularExpression(pattern: "[\\p{L}\\p{M}\\p{N}ـ]+") else {
            return nil
        }
        let tokens: [(value: String, range: Range<String.Index>)] =
            regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
                .compactMap { match in
                    guard let range = Range(match.range, in: text) else { return nil }
                    let value = matchingToken(String(text[range]))
                    return value.isEmpty ? nil : (value, range)
                }

        let targets = sessionTargets
            .map { normalize($0).split(separator: " ")
                .map { matchingToken(String($0)) }
                .filter { !$0.isEmpty }
            }
            .filter { !$0.isEmpty }
            .sorted { $0.count > $1.count }

        for start in tokens.indices {
            for target in targets {
                let end = start + target.count
                guard end <= tokens.count else { continue }
                if tokens[start..<end].map({ $0.value }) == target {
                    if sessionKind == .number {
                        if start > 0, isNumberComponent(tokens[start - 1].value) {
                            continue
                        }
                        if end < tokens.count, isNumberComponent(tokens[end].value) {
                            continue
                        }
                        if end + 1 < tokens.count,
                           ["و", "and"].contains(tokens[end].value),
                           isNumberComponent(tokens[end + 1].value) {
                            continue
                        }
                        if start > 1,
                           ["و", "and"].contains(tokens[start - 1].value),
                           isNumberComponent(tokens[start - 2].value) {
                            continue
                        }
                    }
                    return tokens[start].range.lowerBound..<tokens[end - 1].range.upperBound
                }
            }
        }

        return nil
    }

    // MARK: - Text Normalization
    private func normalize(_ text: String) -> String {
        text
            .folding(
                options: [.diacriticInsensitive, .caseInsensitive],
                locale: nil
            )
            .replacingOccurrences(of: "أ", with: "ا")
            .replacingOccurrences(of: "إ", with: "ا")
            .replacingOccurrences(of: "آ", with: "ا")
            .replacingOccurrences(of: "ـ", with: "")
            .lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .map { word in
                if word.hasSuffix("ى") {
                    return String(word.dropLast()) + "ا"
                }
                if word.hasSuffix("ة") {
                    return String(word.dropLast()) + "ه"
                }
                return word
            }
            .joined(separator: " ")
    }
}
