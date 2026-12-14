import SwiftUI

struct RootView: View {
    @EnvironmentObject private var game: GameViewModel

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            if game.isInGame {
                GameView()
                    .zIndex(1)
                    .transition(.move(edge: .trailing))
            } else {
                HomeView()
                    .zIndex(0)
                    .transition(.move(edge: .leading))
            }
        }
        .animation(.easeInOut(duration: 0.3), value: game.isInGame)
    }
}
