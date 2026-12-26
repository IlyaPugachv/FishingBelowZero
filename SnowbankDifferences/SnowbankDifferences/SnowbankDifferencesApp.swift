import SwiftUI

@main
struct SnowbankDifferencesApp: App {
    @State private var game = LakeGame()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(game)
                .environment(\.layoutDirection, .leftToRight)
                .preferredColorScheme(.dark)
                .tint(Color.copper)
        }
    }
}
