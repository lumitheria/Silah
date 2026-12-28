import SwiftUI

@main
struct SilahApp: App {
    init() { _ = WatchLink.shared }
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                HomeView()
            }
            .environment(\.layoutDirection, .rightToLeft)
        }
    }
}
