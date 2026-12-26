import SwiftUI

@main
struct SilahApp: App {
    @AppStorage("saved_appearance_mode_ar_only")
    private var appearance = "داكن"

    var body: some Scene {
        WindowGroup {
            NavigationStack {
                SilaFlowView()
                    .toolbar(.hidden, for: .navigationBar)
            }
            .environment(\.layoutDirection, .rightToLeft)
            .preferredColorScheme(appearance == "فاتح" ? .light : .dark)
        }
    }
}
