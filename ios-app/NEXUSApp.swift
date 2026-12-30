import SwiftUI

@main
struct NEXUSApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

private struct ContentView: View {
    var body: some View {
        NEXUSWebView()
            .ignoresSafeArea(edges: .bottom)
    }
}
