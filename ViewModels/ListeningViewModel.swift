import Foundation
import Observation

/// العقل حق شاشة الاستماع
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
                self?.heard = true
                self?.isListening = false
            }
        }
    }

    func start() {
        guard !isListening else { return }
        service.start(listeningFor: target)
        isListening = true
    }

    func pause() {
        service.stop()
        isListening = false
    }

    func toggle() {
        isListening ? pause() : start()
    }

    func stop() {
        service.stop()
        isListening = false
    }
}
