import Foundation
import Observation

/// The user's choices, saved on this iPhone as soon as they change.
@MainActor
@Observable
final class AppSettings {
    static let shared = AppSettings()
    /// 0 is the iPhone's own text size.
    static let textSizeSteps = -2...3

    var name: String { didSet { store.set(name, forKey: Key.name) } }
    var alertStyle: AlertStyle {
        didSet {
            store.set(alertStyle.rawValue, forKey: Key.alertStyle)
            store.set(alertStyle.notifierMode, forKey: SilaAlertSettings.modeKey)
        }
    }
    /// 0.2 to 1. Sara's SilaCallNotifier reads the same value.
    var vibrationStrength: Double { didSet { store.set(vibrationStrength, forKey: SilaAlertSettings.intensityKey) } }
    var textSizeStep: Int { didSet { store.set(textSizeStep, forKey: Key.textSize) } }
    /// Appearance and language follow the iPhone until the user picks one in Settings.
    var appearance: AppAppearance { didSet { store.set(appearance.rawValue, forKey: Key.appearance) } }
    var language: AppLanguage { didSet { store.set(language.rawValue, forKey: Key.language) } }
    var hasSeenGuide: Bool { didSet { store.set(hasSeenGuide, forKey: Key.guide) } }
    var hasSeenWelcome: Bool { didSet { store.set(hasSeenWelcome, forKey: Key.welcome) } }

    @ObservationIgnored private let store: UserDefaults

    private enum Key {
        static let name = "name"
        static let alertStyle = "alertStyle"
        static let textSize = "textSizeStep"
        // Earlier versions could store "dark" without the user choosing it, so this key is new.
        static let appearance = "chosenAppearance"
        static let language = "appLanguage"
        static let guide = "hasSeenGuide"
        static let welcome = "hasSeenWelcome"
    }

    init(store: UserDefaults = .standard) {
        self.store = store
        name = store.string(forKey: Key.name) ?? ""
        alertStyle = store.string(forKey: Key.alertStyle).flatMap(AlertStyle.init(rawValue:)) ?? .long
        vibrationStrength = min(max(store.object(forKey: SilaAlertSettings.intensityKey) as? Double ?? 1, 0.2), 1)
        textSizeStep = min(max(store.integer(forKey: Key.textSize), Self.textSizeSteps.lowerBound),
                           Self.textSizeSteps.upperBound)
        appearance = store.string(forKey: Key.appearance).flatMap(AppAppearance.init(rawValue:)) ?? .system
        language = store.string(forKey: Key.language).flatMap(AppLanguage.init(rawValue:)) ?? .system
        hasSeenWelcome = store.bool(forKey: Key.welcome)
        hasSeenGuide = store.bool(forKey: Key.guide)
        store.set(alertStyle.notifierMode, forKey: SilaAlertSettings.modeKey)
    }

    // MARK: Undo

    struct Snapshot {
        fileprivate var name: String
        fileprivate var alertStyle: AlertStyle
        fileprivate var vibrationStrength: Double
        fileprivate var textSizeStep: Int
        fileprivate var appearance: AppAppearance
        fileprivate var language: AppLanguage
    }

    func snapshot() -> Snapshot {
        Snapshot(name: name, alertStyle: alertStyle, vibrationStrength: vibrationStrength,
                 textSizeStep: textSizeStep, appearance: appearance, language: language)
    }

    func restore(_ snapshot: Snapshot) {
        name = snapshot.name
        alertStyle = snapshot.alertStyle
        vibrationStrength = snapshot.vibrationStrength
        textSizeStep = snapshot.textSizeStep
        appearance = snapshot.appearance
        language = snapshot.language
    }
}
