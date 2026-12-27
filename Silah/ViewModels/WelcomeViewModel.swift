import Foundation
import Observation

@MainActor
@Observable
final class WelcomeViewModel {
    var name = ""

    /// The name is optional: people who only use ticket numbers can skip it.
    func finish(settings: AppSettings) {
        settings.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        settings.hasSeenWelcome = true
    }
}
