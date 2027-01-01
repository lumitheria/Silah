import Accessibility
import AVFoundation
import Combine
import Foundation
import Observation
import SwiftUI
import UIKit

/// Runs one waiting session around Sara's ListeningViewModel, which does all the hearing and matching.
/// This class only starts it again when it stops early, pauses it for calls and spoken cards,
/// and tells the screens what is happening.
/// Shared by the Home, Listening, Called and Still Here screens.
@MainActor
@Observable
final class QueueViewModel {
    enum Phase: Equatable {
        /// `heard` shows the name in dark purple for a moment before the ticket appears.
        /// `paused` means the user turned listening off but is still on the listening screen.
        case idle, starting, listening, paused, heard, called
    }

    enum Problem: Equatable {
        case microphoneDenied, speechDenied, dictationMissing, recognizerUnavailable, audioUnavailable
    }

    /// How long to listen without a call before asking "Are you still here?".
    static let idleLimit: TimeInterval = 10 * 60

    private(set) var phase = Phase.idle {
        didSet {
            // A locked iPhone can cut the microphone off, so the screen stays on for the whole wait.
            UIApplication.shared.isIdleTimerDisabled = isUsingMicrophone || phase == .heard
            WatchBridge.shared.send(phase: "\(phase)", ticket: ticketLabel)
        }
    }
    private(set) var ticketLabel = ""
    // Only the reception verification card shows the full registered name.
    private(set) var verificationLabel = ""
    private(set) var verificationIsNumber = false
    /// Raw recognition result, retained after the microphone is released.
    private(set) var detectedCall: SilaDetectedCall?

    /// Display only the matching name and the words that followed it.
    /// Keep the name as entered, and transliterate subsequent names when needed.
    var displayedCall: SilaDetectedCall? {
        guard let detectedCall else { return nil }
        guard detectedCall.kind == .name else { return detectedCall }
        return SilaDetectedCall(
            kind: .name,
            expectedValue: detectedCall.expectedValue,
            matchedText: detectedCall.expectedValue,
            continuation: SilaNameMatcher.displayContinuation(
                detectedCall.continuation,
                matchingInput: detectedCall.expectedValue
            )
        )
    }
    /// How long the user waited before being called.
    private(set) var waitedTime: TimeInterval = 0
    private(set) var isInterrupted = false
    private(set) var isAskingIfStillHere = false
    private(set) var secondsLeft = 10
    private(set) var answerTime = 10
    private(set) var isRetrying = false
    private(set) var isSpeaking = false
    var problem: Problem?
    var isAppActive = true {
        didSet {
            // iOS doesn't always say when an interruption ends, so also try when the user comes back.
            guard isAppActive, !oldValue else { return }
            backgroundFailures = 0
            if isInterrupted {
                interrupted(false)
            } else if phase == .listening, !isSpeaking, listening?.isListening == false {
                quickFailures = 0
                resume()
            }
            endBackgroundTime()
        }
    }

    @ObservationIgnored private var listening: ListeningViewModel?
    @ObservationIgnored private var subscriptions = Set<AnyCancellable>()
    @ObservationIgnored private let alerts = AlertPlayer()
    @ObservationIgnored private let speaker = PhraseSpeaker()
    @ObservationIgnored private let settings: AppSettings
    @ObservationIgnored private var target = WaitTarget.number("")
    @ObservationIgnored private var waitingSince = Date()
    @ObservationIgnored private var idleSince = Date()
    @ObservationIgnored private var lastStart = Date()
    @ObservationIgnored private var quickFailures = 0
    @ObservationIgnored private var backgroundFailures = 0
    @ObservationIgnored private var hasStarted = false
    @ObservationIgnored private var backgroundTime = UIBackgroundTaskIdentifier.invalid
    @ObservationIgnored private var restart: Task<Void, Never>?
    /// The previous session letting go of the microphone.
    @ObservationIgnored private var ending: Task<Void, Never>?
    @ObservationIgnored private var speech: Task<Void, Never>?
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var callFinish: Task<Void, Never>?
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    init(settings: AppSettings) {
        self.settings = settings
        observeAudioChanges()
        WatchBridge.shared.queue = self
        // The name dictionary is large. Reading it early keeps the Start button quick.
        Task.detached(priority: .utility) { _ = SilaNameMatcher.aliases(for: "سارة") }
    }

    // MARK: User actions

    func start(_ target: WaitTarget) {
        guard phase == .idle, target.isValid else { return }
        self.target = target
        verificationLabel = target.label
        verificationIsNumber = target.waitType == .number
        ticketLabel = verificationIsNumber ? target.label : target.spokenText
        waitingSince = Date()
        isRetrying = false
        listen()
    }

    /// Stop the alert when the user opens the verification card, without ending the queue.
    func acknowledgeCall() {
        guard phase == .called else { return }
        alerts.stop()
        LocalNotifier.clear()
    }

    /// "Try again": it wasn't really the user's turn, so keep waiting with the same ticket.
    func retry() {
        guard phase == .called else { return }
        alerts.stop()
        LocalNotifier.clear()
        isRetrying = true
        listen()
    }

    func finish() {
        guard phase == .called else { return }
        alerts.stop()
        LocalNotifier.clear()
        phase = .idle
    }

    /// Turns listening off and stays on the listening screen, so one tap turns it on again.
    func pause() {
        guard isUsingMicrophone else { return }
        endListening()
        phase = .paused
    }

    func unpause() {
        guard phase == .paused else { return }
        // Keeps the listening screen in front while the microphone starts.
        isRetrying = true
        listen()
    }

    /// Back to the home screen.
    func leave() {
        guard phase == .paused else { return }
        phase = .idle
    }

    func keepListening() {
        isAskingIfStillHere = false
        idleSince = Date()
        LocalNotifier.clear()
    }

    private var isUsingMicrophone: Bool { phase == .starting || phase == .listening }

    // MARK: Alert example and speaking cards

    func playAlertExample(_ style: AlertStyle) {
        alerts.play(style, strength: settings.vibrationStrength, isExample: true)
    }

    func stopAlertExample() {
        // Leaving Settings because of a call must not silence the real alert.
        if phase != .heard && phase != .called { alerts.stop() }
    }

    func speak(_ text: String) {
        isSpeaking = true
        speech?.cancel()
        speech = Task {
            // The microphone session can't play sound, and the app must not hear itself.
            if isUsingMicrophone {
                restart?.cancel()
                await listening?.stopAndWait()
            }
            guard !Task.isCancelled else { return }
            let audio = AVAudioSession.sharedInstance()
            // Playback is heard even when the iPhone is in silent mode.
            try? audio.setCategory(.playback, mode: .default, options: [.duckOthers])
            try? audio.setActive(true)
            speaker.speak(text) { [weak self] in self?.speechEnded() }
        }
    }

    func stopSpeaking() {
        guard isSpeaking else { return }
        speech?.cancel()
        speaker.stop()
        speechEnded()
    }

    private func speechEnded() {
        guard isSpeaking else { return }
        isSpeaking = false
        speech = Task {
            // Let the room's echo fade before listening again.
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled, !isSpeaking else { return }
            if phase == .idle || phase == .paused || phase == .called {
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            } else {
                resume()
            }
        }
    }

    // MARK: Listening

    private func listen() {
        stopSpeaking()
        speech?.cancel()
        phase = .starting
        detectedCall = nil
        isInterrupted = false
        isAskingIfStillHere = false
        quickFailures = 0

        let listening = ListeningViewModel(
            target: target.spokenText,
            waitType: target.waitType,
            managesAlertsExternally: true
        )
        self.listening = listening
        hasStarted = false
        subscriptions.removeAll()
        // Each change is read a moment later, when all the values have settled.
        let update = { [weak self] in
            Task { @MainActor in self?.update() }
        }
        listening.$isListening.sink { _ in _ = update() }.store(in: &subscriptions)
        listening.$isBusy.sink { _ in _ = update() }.store(in: &subscriptions)
        listening.$hasDetected.sink { _ in _ = update() }.store(in: &subscriptions)
        listening.$heardTarget.sink { _ in _ = update() }.store(in: &subscriptions)
        listening.$heardContinuation.sink { _ in _ = update() }.store(in: &subscriptions)
        Task {
            // Starting while the last session is still closing would let it switch the new one off.
            await ending?.value
            guard self.listening === listening else { return }
            hasStarted = true
            lastStart = Date()
            listening.start()
        }
    }

    private func update() {
        guard let listening, hasStarted else { return }
        if phase == .heard {
            if let call = listening.detectedCall { detectedCall = call }
            return
        }
        guard isUsingMicrophone else { return }
        if listening.hasDetected { return called() }
        guard !listening.isBusy, !isInterrupted, !isSpeaking else { return }
        if listening.isListening {
            endBackgroundTime()
            guard phase == .starting else { return }
            phase = .listening
            idleSince = Date()
            startTicker()
        } else if phase == .starting {
            abort(Problem(status: listening.status))
        } else {
            restartLater()
        }
    }

    /// Recognition ends by itself after a while, or when the room is quiet. The wait goes on for as
    /// long as the user wants, so this never gives up unless a permission was taken away.
    private func restartLater() {
        guard restart == nil, let listening else { return }
        let problem = Problem(status: listening.status)
        guard problem == .audioUnavailable || problem == .recognizerUnavailable else {
            return loseListening(problem)
        }
        quickFailures = Date().timeIntervalSince(lastStart) < 3 ? quickFailures + 1 : 0
        if !isAppActive {
            requestBackgroundTime()
            backgroundFailures = quickFailures == 0 ? 0 : backgroundFailures + 1
            if backgroundFailures == 3 {
                LocalNotifier.post(
                    title: settings.language.string("Listening is paused"),
                    body: settings.language.string("Open Silah to keep listening for your call.")
                )
            }
        }
        // A number is confirmed 0.8 seconds after it is heard, and starting again would cancel that.
        let shortest = target.waitType == .number ? 0.9 : 0.2
        let delay = quickFailures == 0 ? shortest : min(max(0.25 * pow(2, Double(min(quickFailures, 5))), shortest), 2)
        restart = Task {
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            restart = nil
            resume()
        }
    }

    private func resume() {
        restart?.cancel()
        restart = Task {
            await listening?.stopAndWait()
            guard !Task.isCancelled else { return }
            restart = nil
            guard isUsingMicrophone, !isInterrupted, !isSpeaking else { return }
            lastStart = Date()
            listening?.start()
        }
    }

    /// Keeps iOS from suspending the app in the moment between two recognition sessions.
    private func requestBackgroundTime() {
        guard backgroundTime == .invalid else { return }
        backgroundTime = UIApplication.shared.beginBackgroundTask { [weak self] in
            MainActor.assumeIsolated { self?.endBackgroundTime() }
        }
    }

    private func endBackgroundTime() {
        guard backgroundTime != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTime)
        backgroundTime = .invalid
    }

    private func observeAudioChanges() {
        let center = NotificationCenter.default
        // A phone call or another app takes the microphone, then gives it back.
        observers.append(center.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: nil
        ) { [weak self] note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let hasBegun = raw.flatMap(AVAudioSession.InterruptionType.init) == .began
            Task { @MainActor in self?.interrupted(hasBegun) }
        })
        // The input changed, for example because headphones were connected, and the microphone stopped.
        observers.append(center.addObserver(
            forName: .AVAudioEngineConfigurationChange, object: nil, queue: nil
        ) { [weak self] note in
            guard let engine = note.object as? AVAudioEngine else { return }
            Task { @MainActor [weak engine] in
                // Starting and stopping also cause this. Act only if this engine is still in use and still off.
                try? await Task.sleep(for: .seconds(1.5))
                if let engine, !engine.isRunning { self?.microphoneChanged() }
            }
        })
    }

    private func interrupted(_ hasBegun: Bool) {
        guard phase == .listening, !isSpeaking, isInterrupted != hasBegun else { return }
        isInterrupted = hasBegun
        if hasBegun {
            restart?.cancel()
            restart = nil
            Task { await listening?.stopAndWait() }
        } else {
            resume()
        }
    }

    private func microphoneChanged() {
        if phase == .listening, listening?.isListening == true, !isInterrupted, !isSpeaking { resume() }
    }

    private func abort(_ problem: Problem) {
        endListening()
        phase = .idle
        self.problem = problem
    }

    private func loseListening(_ problem: Problem) {
        endListening()
        phase = .idle
        alerts.nudge()
        report(problem)
    }

    private func called() {
        guard let listening, isUsingMicrophone else { return }
        waitedTime = Date().timeIntervalSince(waitingSince)
        detectedCall = listening.detectedCall
        restart?.cancel()
        restart = nil
        ticker?.cancel()
        ticker = nil
        isAskingIfStillHere = false
        phase = .heard
        stopSpeaking()

        // The local notification is immediate. Keep the same recognition
        // session briefly so the rest of the name can reach the screen.
        // Defer vibration/flash until recording ends to avoid detecting
        // the vibrations or our own accessibility announcement as speech.
        callFinish?.cancel()
        callFinish = Task { [weak self, weak listening] in
            guard let self, let listening else { return }
            let captureContinuation = listening.sessionKind == .name
            if captureContinuation {
                do {
                    try await Task.sleep(for: .seconds(1.6))
                } catch { return }
            }
            guard self.phase == .heard, self.listening === listening else { return }
            if let call = listening.detectedCall { self.detectedCall = call }
            self.callFinish = nil
            self.endListening(captureFinalTranscript: captureContinuation)
            await self.ending?.value
            guard self.phase == .heard else { return }
            if let call = listening.detectedCall { self.detectedCall = call }
            self.alerts.play(self.settings.alertStyle, strength: self.settings.vibrationStrength)
            self.phase = .called
            if self.isAppActive {
                AccessibilityNotification.Announcement(self.settings.language.string("It's your turn!")).post()
            }
        }
    }

    private func endListening(captureFinalTranscript: Bool = false) {
        callFinish?.cancel()
        callFinish = nil
        subscriptions.removeAll()
        restart?.cancel()
        restart = nil
        ticker?.cancel()
        ticker = nil
        isAskingIfStillHere = false
        if let listening {
            ending = Task { await listening.stopAndWait(captureFinalTranscript: captureFinalTranscript) }
        }
        listening = nil
        endBackgroundTime()
    }

    private func report(_ problem: Problem) {
        self.problem = problem
        if !isAppActive {
            LocalNotifier.post(title: settings.language.string(problem.title), body: settings.language.string(problem.message))
        }
    }

    // MARK: "Are you still here?"

    private func startTicker() {
        ticker?.cancel()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard let self, !Task.isCancelled else { return }
                self.tick()
            }
        }
    }

    private func tick() {
        guard phase == .listening else { return }
        guard isAskingIfStillHere else {
            if Date().timeIntervalSince(idleSince) >= Self.idleLimit { askIfStillHere() }
            return
        }
        // Count down only while the user can see the question, so a phone in a pocket keeps listening.
        guard isAppActive else { return }
        secondsLeft -= 1
        // Only the user turns listening off, so no answer means "keep going".
        if secondsLeft <= 0 { keepListening() }
    }

    private func askIfStillHere() {
        // Assistive technology users need longer to reach the buttons.
        let needsMoreTime = UIAccessibility.isVoiceOverRunning || UIAccessibility.isSwitchControlRunning
        answerTime = needsMoreTime ? 60 : 10
        secondsLeft = answerTime
        isAskingIfStillHere = true
        alerts.nudge()
        if !isAppActive {
            LocalNotifier.post(
                title: settings.language.string("Are you still here?"),
                body: settings.language.string("A long time has passed without a call. We'll keep listening unless you stop.")
            )
        }
    }
}

extension QueueViewModel.Problem {
    /// Reads the reason from the status text of Sara's SilaSpeechService.
    init(status: String) {
        switch status {
        case "Microphone permission denied": self = .microphoneDenied
        case "Speech recognition permission denied": self = .speechDenied
        case "On-device recognition unsupported": self = .dictationMissing
        case "Language not supported", "Speech recognition unavailable", "Speech recognition unavailable on-device": self = .recognizerUnavailable
        default: self = .audioUnavailable
        }
    }

    var title: LocalizedStringResource {
        switch self {
        case .microphoneDenied: "Microphone access is off"
        case .speechDenied: "Speech recognition is off"
        case .dictationMissing, .recognizerUnavailable, .audioUnavailable: "Can't listen right now"
        }
    }

    var message: LocalizedStringResource {
        switch self {
        case .microphoneDenied: "Allow the microphone in Settings so we can hear your call."
        case .speechDenied: "Allow speech recognition in Settings so we can find your number."
        case .dictationMissing: "This iPhone can't recognize Arabic speech yet. In Settings > General > Keyboard, add an Arabic keyboard and turn on Dictation."
        case .recognizerUnavailable: "Speech recognition isn't available right now. Please try again."
        case .audioUnavailable: "The microphone couldn't start. Close other apps that use it and try again."
        }
    }

    var needsSettings: Bool {
        self == .microphoneDenied || self == .speechDenied
    }
}
