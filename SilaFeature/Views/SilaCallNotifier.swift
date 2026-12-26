import Foundation
import Combine
import UserNotifications

#if os(iOS)
import UIKit
import AVFoundation
import CoreHaptics
#endif

// Shared settings contract. Use these same keys in the team's SettingsView.
// Do not create another copy of these preferences in a different file.
enum SilaAlertSettings {
    static let vibrationKey = "sila.alert.vibration"
    static let flashKey = "sila.alert.flash"
    static let intensityKey = "sila.alert.intensity"

    static let defaultVibration = true
    static let defaultFlash = false
    static let defaultIntensity = 1.0

    static var vibrationEnabled: Bool {
        UserDefaults.standard.object(forKey: vibrationKey) as? Bool
            ?? defaultVibration
    }

    static var flashEnabled: Bool {
        UserDefaults.standard.object(forKey: flashKey) as? Bool
            ?? defaultFlash
    }

    static var intensity: Float {
        let value = UserDefaults.standard.object(forKey: intensityKey) as? Double
            ?? defaultIntensity
        guard value.isFinite else { return Float(defaultIntensity) }
        return Float(min(max(value, 0.2), 1.0))
    }
}

@MainActor
final class SilaCallNotifier: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    #if os(iOS)
    private var hapticEngine: CHHapticEngine?
    private var hapticPlayer: (any CHHapticPatternPlayer)?
    private var flashTask: Task<Void, Never>?
    #endif

    func prepare() async {
        let center = UNUserNotificationCenter.current()

        // Keep the team's app-level delegate if one exists.
        if center.delegate == nil {
            center.delegate = self
        }

        do {
            _ = try await center.requestAuthorization(options: [.alert])
        } catch {
            print("Notification permission:", error.localizedDescription)
        }
    }

    // Called only after a match, not when the microphone button is pressed.
    func notifyCall() {
        sendNotification()

        #if os(iOS)
        // Read current preferences on every detection.
        if SilaAlertSettings.vibrationEnabled {
            vibrate(intensity: SilaAlertSettings.intensity)
        }

        if SilaAlertSettings.flashEnabled {
            flashOnce()
        }
        #endif
    }

    private func sendNotification() {
        let content = UNMutableNotificationContent()
        content.title = "صِلة — نداء محتمل"
        content.body = "قد يكون تم النداء بدورك. يرجى التحقق."

        // Keep notifications silent and personal data off the lock screen.
        let request = UNNotificationRequest(
            identifier: UUID().uuidString,
            content: content,
            trigger: nil
        )

        Task {
            do {
                try await UNUserNotificationCenter.current().add(request)
            } catch {
                print("Local notification:", error.localizedDescription)
            }
        }
    }

    // Stop our flash when moving away from the listening screen.
    func cancelVisualAlert() {
        #if os(iOS)
        flashTask?.cancel()
        #endif
    }

    #if os(iOS)
    private func vibrate(intensity: Float) {
        let session = AVAudioSession.sharedInstance()

        do {
            // Keep the existing recording configuration unchanged.
            try session.setAllowHapticsAndSystemSoundsDuringRecording(true)
        } catch {
            print("Haptic configuration:", error.localizedDescription)
        }

        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
            fallbackHaptic(intensity: intensity)
            return
        }

        do {
            let engine = try CHHapticEngine(audioSession: session)
            engine.playsHapticsOnly = true
            engine.isAutoShutdownEnabled = true
            hapticEngine = engine
            try engine.start()

            let events = [0.0, 0.40].map { time in
                CHHapticEvent(
                    eventType: .hapticContinuous,
                    parameters: [
                        CHHapticEventParameter(
                            parameterID: .hapticIntensity,
                            value: intensity
                        ),
                        CHHapticEventParameter(
                            parameterID: .hapticSharpness,
                            value: 0.65
                        )
                    ],
                    relativeTime: time,
                    duration: 0.22
                )
            }

            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            hapticPlayer = player
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            print("Core Haptics:", error.localizedDescription)
            fallbackHaptic(intensity: intensity)
        }
    }

    private func fallbackHaptic(intensity: Float) {
        let style: UIImpactFeedbackGenerator.FeedbackStyle =
            intensity > 0.66 ? .heavy : (intensity > 0.4 ? .medium : .light)
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    // Opt-in single, short rear torch pulse. No strobing or camera capture.
    private func flashOnce() {
        guard flashTask == nil,
              UIApplication.shared.applicationState == .active,
              let device = AVCaptureDevice.default(
                .builtInWideAngleCamera, for: .video, position: .back
              ),
              device.hasTorch, device.isTorchAvailable,
              device.isTorchModeSupported(.on),
              device.isTorchModeSupported(.off) else { return }

        flashTask = Task { @MainActor [weak self] in
            defer { self?.flashTask = nil }
            guard !Task.isCancelled,
                  self != nil,
                  UIApplication.shared.applicationState == .active,
                  SilaAlertSettings.flashEnabled else { return }

            do {
                try device.lockForConfiguration()
                // Never take over a torch that's already on.
                guard device.torchMode == .off, device.isTorchAvailable else {
                    device.unlockForConfiguration()
                    return
                }
                do {
                    try device.setTorchModeOn(level: 0.25)
                } catch {
                    device.unlockForConfiguration()
                    throw error
                }
                device.unlockForConfiguration()

                // Turn off the torch even if the task is cancelled.
                defer {
                    do {
                        try device.lockForConfiguration()
                        device.torchMode = .off
                        device.unlockForConfiguration()
                    } catch {
                        print("Torch off:", error.localizedDescription)
                    }
                }

                try? await Task.sleep(for: .milliseconds(450))
            } catch {
                print("Torch:", error.localizedDescription)
            }
        }
    }
    #endif

    // Display the local notification even while the app is open.
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }
}
