import AudioToolbox
import AVFoundation
import CoreHaptics
import UIKit
import UserNotifications

/// Plays the alert the user picked: a long strong vibration, a short one or the flashlight.
@MainActor
final class AlertPlayer {
    private var task: Task<Void, Never>?
    private var haptics: CHHapticEngine?
    /// 1 is the strongest.
    private var strength = 1.0

    func play(_ style: AlertStyle, strength: Double = 1, isExample: Bool = false) {
        stop()
        self.strength = strength
        task = Task {
            switch style {
            case .long:
                await vibrateStrongly(seconds: isExample ? 4 : 10)
            case .short:
                await vibrate(times: 2, every: 1)
            case .flash:
                await flash(times: isExample ? 3 : 25)
            }
        }
    }

    func nudge() {
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
    }

    func stop() {
        task?.cancel()
        task = nil
        haptics?.stop()
        haptics = nil
        setTorch(on: false)
        ScreenFlash.shared.end()
    }

    private func vibrate(times: Int, every seconds: Double) async {
        for _ in 0..<times {
            if Task.isCancelled { return }
            if isSofter {
                playHaptics(seconds: 0.5)
            } else {
                AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
            }
            try? await Task.sleep(for: .seconds(seconds))
        }
    }

    /// The strongest the iPhone can do: its normal vibration restarted before it fades, with
    /// full-strength haptics and hard knocks on top. Core Haptics doesn't work in the background;
    /// there the normal vibration carries on alone.
    private func vibrateStrongly(seconds: Int) async {
        // Without this, iOS mutes vibration while the microphone is on.
        try? AVAudioSession.sharedInstance().setAllowHapticsAndSystemSoundsDuringRecording(true)
        for _ in 0..<(seconds * 2) {
            if Task.isCancelled { return }
            if !isSofter { AudioServicesPlaySystemSound(kSystemSoundID_Vibrate) }
            playHaptics(seconds: 0.5)
            try? await Task.sleep(for: .milliseconds(500))
        }
    }

    /// The normal vibration has one strength only, so a softer alert uses haptics alone.
    private var isSofter: Bool { strength < 1 && canPlayHaptics }

    private var canPlayHaptics: Bool {
        UIApplication.shared.applicationState == .active && CHHapticEngine.capabilitiesForHardware().supportsHaptics
    }

    private func playHaptics(seconds: TimeInterval) {
        guard canPlayHaptics else { return }
        do {
            let engine = try haptics ?? CHHapticEngine()
            engine.playsHapticsOnly = true
            haptics = engine
            // Does nothing when the engine is already running.
            try engine.start()
            let rumble = CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: parameters(sharpness: 0.4),
                relativeTime: 0,
                duration: seconds
            )
            let knocks = stride(from: 0, to: seconds, by: 0.1).map { time in
                CHHapticEvent(eventType: .hapticTransient, parameters: parameters(sharpness: 0.8), relativeTime: time)
            }
            let pattern = try CHHapticPattern(events: [rumble] + knocks, parameters: [])
            try engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
        } catch {
            haptics = nil
        }
    }

    private func parameters(sharpness: Float) -> [CHHapticEventParameter] {
        [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(strength)),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
        ]
    }

    /// About one flash per second, well below the three per second that can trigger seizures.
    private func flash(times: Int) async {
        // Also vibrate once: iOS doesn't allow the flashlight while the app is in the background.
        nudge()
        for _ in 0..<times {
            if Task.isCancelled { return }
            ScreenFlash.shared.set(on: true)
            try? await Task.sleep(for: .milliseconds(450))
            if Task.isCancelled { return }
            ScreenFlash.shared.set(on: false)
            try? await Task.sleep(for: .milliseconds(450))
        }
    }

    private func setTorch(on: Bool) {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch, device.isTorchAvailable,
              (try? device.lockForConfiguration()) != nil else { return }
        device.torchMode = on ? .on : .off
        device.unlockForConfiguration()
    }
}

enum LocalNotifier {
    static func post(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.interruptionLevel = .timeSensitive
        let request = UNNotificationRequest(identifier: "silah.status", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    static func clear() {
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }
}


/// فلاش الشاشة: الشاشة كلها تومض أبيض، والسطوع يرتفع مؤقتًا
@MainActor
final class ScreenFlash {
    static let shared = ScreenFlash()
    private var window: UIWindow?
    private weak var screen: UIScreen?
    private var savedBrightness: CGFloat?

    func set(on: Bool) {
        if window == nil {
            guard let scene = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene })
                .first(where: { $0.activationState == .foregroundActive }) else { return }
            let flashWindow = UIWindow(windowScene: scene)
            flashWindow.windowLevel = .alert + 1
            flashWindow.isUserInteractionEnabled = false
            flashWindow.backgroundColor = .white
            flashWindow.alpha = 0
            flashWindow.isHidden = false
            window = flashWindow
            screen = scene.screen
            savedBrightness = scene.screen.brightness
            scene.screen.brightness = 1
        }
        UIView.animate(withDuration: 0.15) { self.window?.alpha = on ? 1 : 0 }
    }

    func end() {
        window?.isHidden = true
        window = nil
        if let savedBrightness { screen?.brightness = savedBrightness }
        savedBrightness = nil
    }
}
