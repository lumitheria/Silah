import Foundation
import WatchConnectivity

/// 📱⇄⌚ الجسر بين الجوال والساعة
@MainActor
final class WatchBridge: NSObject {
    static let shared = WatchBridge()

    /// الجرس حق سارة — نحتاجه عشان ننفّذ أوامر الساعة
    weak var queue: QueueViewModel?

    private var lastMessage: [String: Any]?

    private override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    /// 📱➡️⌚ يرسل حالة الاستماع للساعة
    func send(phase: String, ticket: String) {
        lastMessage = ["phase": phase, "ticket": ticket, "sentAt": Date().timeIntervalSince1970]
        flush()
    }

    fileprivate func flush() {
        guard WCSession.isSupported(), let message = lastMessage else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired, session.isWatchAppInstalled else { return }
        try? session.updateApplicationContext(message)
        if session.isReachable {
            session.sendMessage(message, replyHandler: nil, errorHandler: nil)
        }
    }

    /// ⌚➡️📱 أمر جاي من الساعة
    fileprivate func handle(command: String) {
        guard let queue else { return }
        switch command {
        case "pause": queue.pause()        // وقّف الاستماع
        case "unpause": queue.unpause()    // كمّل الاستماع
        case "finish": queue.finish()      // «تم»
        case "retry": queue.retry()        // «استمع مرة ثانية»
        default: break
        }
        flush()   // نرسل للساعة الحالة الصحيحة بعد الأمر
    }
}

extension WatchBridge: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        Task { @MainActor in WatchBridge.shared.flush() }
    }
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }

    /// الساعة تسأل «موجود؟» أو ترسل أمر، وتنتظر رد
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any], replyHandler: @escaping ([String: Any]) -> Void) {
        let command = message["command"] as? String
        replyHandler(["pong": true])   // ✋ «إيه موجود»
        if let command {
            Task { @MainActor in WatchBridge.shared.handle(command: command) }
        }
    }

    /// أمر من الساعة بدون انتظار رد
    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let command = message["command"] as? String else { return }
        Task { @MainActor in WatchBridge.shared.handle(command: command) }
    }
}
