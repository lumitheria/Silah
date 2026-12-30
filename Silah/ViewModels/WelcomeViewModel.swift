import Foundation
import Observation

@MainActor
@Observable
final class WelcomeViewModel {
    var name = ""

    var canFinish: Bool {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return clean.isEmpty || WaitTarget.isFullName(clean)
    }

    /// The name is optional: people who only use ticket numbers can skip it.
    func finish(settings: AppSettings) {
        guard canFinish else { return }
        settings.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        settings.hasSeenWelcome = true
    }
}
