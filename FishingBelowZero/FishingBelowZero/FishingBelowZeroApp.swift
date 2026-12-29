import SwiftUI

@main
struct FishingBelowZeroApp: App {
    @State private var game = LakeGame()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(game)
                .environment(\.layoutDirection, .leftToRight)
                .preferredColorScheme(.dark)
                .fontDesign(.rounded)
                .tint(Color.catchGold)
        }
    }
}
