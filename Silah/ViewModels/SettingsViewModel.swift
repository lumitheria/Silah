import Foundation
import Observation

/// Changes apply right away so the user can see them. Save keeps them; Cancel and Back undo them.
@MainActor
@Observable
final class SettingsViewModel {
    @ObservationIgnored private var original: AppSettings.Snapshot?

    func begin(_ settings: AppSettings) {
        if original == nil { original = settings.snapshot() }
    }

    func save(_ settings: AppSettings) {
        settings.name = settings.name.trimmingCharacters(in: .whitespacesAndNewlines)
        original = settings.snapshot()
    }

    func cancel(_ settings: AppSettings) {
        if let original { settings.restore(original) }
    }
}
