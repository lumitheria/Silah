import Foundation
import Combine
import WatchConnectivity

// حالات الانتظار
enum WatchStatus: String {
    case idle       // ما بدأ
    case listening  // يسمع
    case turn       // جا دورك
}

@MainActor
final class WatchLink: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = WatchLink()

    @Published var status: WatchStatus = .idle
    @Published var name: String = ""

    // يفتح خط الاتصال
    private override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    // يرسل الحالة للجهاز الثاني
    func send(_ newStatus: WatchStatus, name newName: String) {
        status = newStatus
        name = newName

        let session = WCSession.default
        guard session.activationState == .activated else { return }

        let message: [String: Any] = [
            "status": newStatus.rawValue,
            "name": newName,
            "time": Date().timeIntervalSince1970
        ]
        // يحفظ آخر حالة، وتوصل حتى لو الثاني مقفل الحين
        try? session.updateApplicationContext(message)
        // يرسل فورًا لو التطبيق الثاني مفتوح
        if session.isReachable {
            session.sendMessage(message, replyHandler: nil, errorHandler: nil)
        }
    }

    // يستقبل من الجهاز الثاني
    nonisolated private func receive(_ data: [String: Any]) {
        guard let raw = data["status"] as? String else { return }
        let newName = data["name"] as? String ?? ""
        Task { @MainActor in
            guard let newStatus = WatchStatus(rawValue: raw) else { return }
            self.status = newStatus
            self.name = newName
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        receive(message)
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        receive(applicationContext)
    }

    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {}

    #if os(iOS)
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        WCSession.default.activate()
    }
    #endif
}

