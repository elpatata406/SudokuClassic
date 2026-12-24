import SwiftUI

struct RootView: View {
    @EnvironmentObject private var game: GameViewModel
    @StateObject private var giantGame = GiantGameViewModel()
    @StateObject private var multiGame = MultiGameViewModel()

    @State private var selectedTab: AppTab = .classic
    @State private var transitionForward = true

    private var isAnyGameActive: Bool {
        game.isInGame || giantGame.isInGame || multiGame.isInGame
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.background.ignoresSafeArea()

            // Contenido de la pestaña activa con transición direccional suave.
            Group {
                switch selectedTab {
                case .classic:
                    classicTabContent
                case .giant25:
                    GiantSudokuTabView()
                        .environmentObject(giantGame)
                case .samurai:
                    MultiSudokuTabView()
                        .environmentObject(multiGame)
                }
            }
            .id(selectedTab)
            .transition(
                .asymmetric(
                    insertion: .move(edge: transitionForward ? .trailing : .leading).combined(with: .opacity),
                    removal: .move(edge: transitionForward ? .leading : .trailing).combined(with: .opacity)
                )
            )

            // Barra inferior flotante estilo Liquid Glass (oculta dentro de una partida).
            if !isAnyGameActive {
                LiquidGlassTabBar(
                    selection: Binding(
                        get: { selectedTab },
                        set: { newTab in
                            guard newTab != selectedTab else { return }
                            transitionForward = newTab.rawValue > selectedTab.rawValue
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
                                selectedTab = newTab
                            }
                        }
                    )
                )
                .padding(.bottom, 8)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.28), value: isAnyGameActive)
    }

    private var classicTabContent: some View {
        ZStack {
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
