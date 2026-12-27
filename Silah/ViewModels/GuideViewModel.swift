import Foundation
import Observation

/// The first-launch guide: a spotlight that moves over the real buttons and explains each one.
@MainActor
@Observable
final class GuideViewModel {
    enum Step: Int, CaseIterable, Identifiable {
        case microphone, waitType, field, start, cards, settings
        var id: Self { self }

        /// These buttons are inside the panel that opens from the microphone.
        var needsPanel: Bool { [.waitType, .field, .start].contains(self) }
    }

    /// Nil while the guide is not showing.
    private(set) var step: Step?
    /// Where each button is on the screen.
    private(set) var frames: [Step: CGRect] = [:]

    var isLast: Bool { step == Step.allCases.last }

    func begin(settings: AppSettings) {
        if step == nil, !settings.hasSeenGuide { step = .microphone }
    }

    func next(settings: AppSettings) {
        guard let current = step else { return }
        if let following = Step(rawValue: current.rawValue + 1) {
            step = following
        } else {
            finish(settings: settings)
        }
    }

    func finish(settings: AppSettings) {
        step = nil
        settings.hasSeenGuide = true
    }

    func setFrame(_ frame: CGRect, for step: Step) {
        if frames[step] != frame { frames[step] = frame }
    }
}
