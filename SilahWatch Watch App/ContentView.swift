import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            TabView {
                WatchListeningView()
                WatchTurnView()
                WatchDisconnectedView()
            }
            .tabViewStyle(.verticalPage)
        }
    }
}

#Preview {
    ContentView()
}
