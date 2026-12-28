import Foundation
import Observation

/// العقل حق شاشة الاستماع
@MainActor // جديد
@Observable
final class ListeningViewModel {
    let target: String
    private(set) var isListening = false
    var heard = false

    private let service: ListeningService

    init(target: String, service: ListeningService = MockListeningService()) {
        self.target = target
        self.service = service
        service.onTargetHeard = { [weak self] in
            DispatchQueue.main.async {
                guard let self else { return }
                self.heard = true
                self.isListening = false
                WatchLink.shared.send(.turn, name: self.target) // جديد: جا دورك
            }
        }
    }

    func start() {
        guard !isListening else { return }
        service.start(listeningFor: target)
        isListening = true
        WatchLink.shared.send(.listening, name: target) // جديد: بدأ يسمع
    }

    func pause() {
        service.stop()
        isListening = false
        tellWatchStopped() // جديد
    }

    func toggle() {
        isListening ? pause() : start()
    }

    func stop() {
        service.stop()
        isListening = false
        tellWatchStopped() // جديد
    }

    // جديد: يبلغ الساعة أنه وقف، إلا لو طالع فيها «جا دورك»
    private func tellWatchStopped() {
        guard WatchLink.shared.status != .turn else { return }
        WatchLink.shared.send(.idle, name: target)
    }
}
