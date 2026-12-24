import SwiftUI

@main
struct SilahApp: App {
    var body: some Scene {
        WindowGroup {
            NavigationStack {
                HomeView()
            }
            .environment(\.layoutDirection, .rightToLeft)
        }
    }
}
