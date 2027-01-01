import SwiftUI
import WatchConnectivity
import WatchKit

/// الشاشات اللي ممكن تطلع في الساعة
enum WatchScreen {
    case waiting     // ⏳ الجوال ما بدأ يسمع
    case listening   // 🎙️ الجوال يسمع
    case paused      // ⏸️ الاستماع موقوف
    case turn        // 🎫 جاء دورك
}

/// 🧠 مخ الساعة: يستقبل من الجوال، ويرسل له أوامر
@MainActor
@Observable
final class WatchFlowViewModel: NSObject {
    static let shared = WatchFlowViewModel()

    var screen: WatchScreen = .waiting
    var ticket = ""
    var showDisconnected = false   // 📵 شاشة انقطاع الاتصال

    @ObservationIgnored private var buzz: Task<Void, Never>?
    @ObservationIgnored private var watchdog: Task<Void, Never>?
    @ObservationIgnored private var misses = 0   // كم مرة سألنا الجوال وما رد

    private override init() {
        super.init()
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
        startWatchdog()
    }

    // MARK: 📱➡️⌚ من الجوال

    /// يترجم حالة الجوال لشاشة ساعة
    func apply(phase: String, ticket: String) {
        markAlive()
        if !ticket.isEmpty { self.ticket = ticket }
        let newScreen: WatchScreen
        switch phase {
        case "starting", "listening": newScreen = .listening
        case "paused": newScreen = .paused
        case "heard", "called": newScreen = .turn
        default: newScreen = .waiting
        }
        guard newScreen != screen else { return }
        screen = newScreen
        if newScreen == .turn { playTurnHaptics() }
    }

    // MARK: ⌚➡️📱 أزرار الساعة

    /// 🎙️ زر المايك: يوقف أو يكمّل الاستماع في الجوال
    func toggleMic() {
        switch screen {
        case .listening:
            screen = .paused
            send("pause")
        case .paused:
            screen = .listening
            send("unpause")
        default:
            break
        }
    }

    /// 🎫 «تم»
    func done() {
        buzz?.cancel()
        screen = .waiting
        send("finish")
    }

    /// 🎫 «استمع مرة ثانية»
    func relisten() {
        buzz?.cancel()
        screen = .listening
        send("retry")
    }

    /// 📵 «فهمت»
    func dismissDisconnected() {
        showDisconnected = false
        misses = 0
    }

    private func send(_ command: String) {
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        session.sendMessage(
            ["command": command],
            replyHandler: { @Sendable _ in
                Task { @MainActor in WatchFlowViewModel.shared.markAlive() }
            },
            errorHandler: { @Sendable _ in }
        )
    }

    // MARK: 🙋‍♀️ «جوال، انت موجود؟»

    /// الجوال رد ✋
    func markAlive() {
        misses = 0
        if showDisconnected { showDisconnected = false }
    }

    /// الجوال ما رد
    fileprivate func phoneMissed() {
        misses += 1
        if misses >= 3 { showDisconnected = true }   // 3 مرات ورا بعض ≈ 9 ثواني
    }

    private func startWatchdog() {
        watchdog = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(3))
                checkPhone()
            }
        }
    }

    private func checkPhone() {
        // نسأل بس وقت الانتظار، والساعة صاحية (مو اليد نازلة)
        let waiting = screen == .listening || screen == .paused
        guard waiting, WKApplication.shared().applicationState == .active else {
            misses = 0
            return
        }
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        guard session.isReachable else {
            phoneMissed()
            return
        }
        session.sendMessage(
            ["ping": true],
            replyHandler: { @Sendable _ in
                Task { @MainActor in WatchFlowViewModel.shared.markAlive() }
            },
            errorHandler: { @Sendable _ in
                Task { @MainActor in WatchFlowViewModel.shared.phoneMissed() }
            }
        )
    }

    // MARK: 📳

    /// اهتزاز 3 مرات لما يجي الدور
    private func playTurnHaptics() {
        buzz?.cancel()
        buzz = Task {
            for _ in 0..<3 {
                guard !Task.isCancelled else { return }
                WKInterfaceDevice.current().play(.notification)
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }
}

extension WatchFlowViewModel: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith activationState: WCSessionActivationState, error: Error?) {
        let phase = session.receivedApplicationContext["phase"] as? String
        let ticket = session.receivedApplicationContext["ticket"] as? String ?? ""
        Task { @MainActor in
            if let phase { WatchFlowViewModel.shared.apply(phase: phase, ticket: ticket) }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let phase = applicationContext["phase"] as? String ?? ""
        let ticket = applicationContext["ticket"] as? String ?? ""
        Task { @MainActor in WatchFlowViewModel.shared.apply(phase: phase, ticket: ticket) }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        guard let phase = message["phase"] as? String else { return }
        let ticket = message["ticket"] as? String ?? ""
        Task { @MainActor in WatchFlowViewModel.shared.apply(phase: phase, ticket: ticket) }
    }
}
