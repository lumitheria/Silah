import Observation

/// Decides which screen is in front.
@MainActor
@Observable
final class RootViewModel {
    enum Page: String, Identifiable {
        case settings, phrases
        var id: Self { self }
    }

    var page: Page?
    let guide = GuideViewModel()
    private(set) var isShowingSplash = true
    private(set) var isShowingSaved = false
    @ObservationIgnored private var toast: Task<Void, Never>?

    func finishSplash() async {
        do {
            try await Task.sleep(for: .seconds(3.2))
        } catch { return }
        skipSplash()
    }

    func skipSplash() {
        guard isShowingSplash else { return }
        isShowingSplash = false
    }

    func showSaved() {
        toast?.cancel()
        isShowingSaved = true
        toast = Task {
            try? await Task.sleep(for: .seconds(2))
            if !Task.isCancelled { isShowingSaved = false }
        }
    }

    /// The call and the "Are you still here?" question must not be hidden behind another page.
    func showQueue() {
        page = nil
    }
}
