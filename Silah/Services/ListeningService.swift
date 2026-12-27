import Foundation

/// أي طريقة استماع لازم تطبق هالدوال: اليوم تجريبية، وبعدين المودل
protocol ListeningService: AnyObject {
    var onTargetHeard: (() -> Void)? { get set }
    func start(listeningFor target: String)
    func stop()
}

/// نسخة تجريبية: ما تسمع شي فعليًا للحين
final class MockListeningService: ListeningService {
    var onTargetHeard: (() -> Void)?
    private(set) var isRunning = false

    func start(listeningFor target: String) {
        isRunning = true
        // TODO: هنا بنشغّل المايك والمودل
    }

    func stop() {
        isRunning = false
    }
}
