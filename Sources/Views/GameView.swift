import SwiftUI

struct GameView: View {
    @EnvironmentObject private var game: GameViewModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var confirmExit = false

    var body: some View {
        ZStack {
            VStack(spacing: 14) {
                topBar
                infoBar
                boardArea
                actionBar
                NumberPadView()
            }
            .padding(.horizontal, 14)
            .padding(.top, 6)
            .padding(.bottom, 8)

            if game.state == .paused {
                PauseOverlay(onExit: { game.exitToMenu() })
                    .transition(.opacity)
            }

            if game.isFinished {
                ResultOverlay()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: game.state)
        .onChange(of: scenePhase) { phase in
            if phase != .active { game.pause() }
        }
        .confirmationDialog(
            "¿Salir de la partida?",
            isPresented: $confirmExit,
            titleVisibility: .visible
        ) {
            Button("Salir al menú", role: .destructive) { game.exitToMenu() }
            Button("Seguir jugando", role: .cancel) {}
        } message: {
            Text("Perderás el progreso de esta partida.")
        }
    }

    // MARK: Barra superior

    private var topBar: some View {
        HStack {
            CircleIconButton(systemName: "chevron.left", isEnabled: true) {
                requestExit()
            }
            Spacer()
            VStack(spacing: 2) {
                Text(game.difficulty.title)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                Text(game.mode.title)
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .foregroundColor(.secondary)
            }
            Spacer()
            CircleIconButton(systemName: "pause.fill", isEnabled: game.state == .playing) {
                game.pause()
            }
        }
    }

    private func requestExit() {
        switch game.state {
        case .playing, .paused:
            confirmExit = true
        default:
            game.exitToMenu()
        }
    }

    // MARK: Fallos y tiempo

    private var infoBar: some View {
        HStack {
            HStack(spacing: 6) {
                Image(systemName: "xmark.octagon.fill")
                Text("Fallos \(game.mistakesText)")
                    .monospacedDigit()
            }
            .foregroundColor(game.mistakes > 0 ? Theme.danger : Color.secondary)

            Spacer()

            if game.mode == .timed {
                HStack(spacing: 6) {
                    Image(systemName: "timer")
                    Text(game.remainingTime.clock)
                        .monospacedDigit()
                }
                .foregroundColor(game.remainingTime <= 30 ? Theme.danger : Color.primary)
            } else if game.showTimer {
                HStack(spacing: 6) {
                    Image(systemName: "clock")
                    Text(game.elapsed.clock)
                        .monospacedDigit()
                }
                .foregroundColor(Color.secondary)
            }
        }
        .font(.system(size: 15, weight: .semibold, design: .rounded))
        .padding(.horizontal, 4)
    }

    // MARK: Tablero

    private var boardArea: some View {
        ZStack {
            if game.cells.count == 81 {
                BoardView()
                    .opacity(game.state == .paused ? 0 : 1)
            }
            if game.state == .loading {
                LoadingCard(difficulty: game.difficulty)
            }
        }
        .frame(maxWidth: .infinity)
        .aspectRatio(1, contentMode: .fit)
    }

    // MARK: Acciones

    private var actionBar: some View {
        HStack(spacing: 10) {
            ActionButton(
                title: "Deshacer",
                systemName: "arrow.uturn.backward",
                isOn: false,
                badge: nil,
                isEnabled: game.canUndo
            ) { game.undo() }

            ActionButton(
                title: "Borrar",
                systemName: "eraser.fill",
                isOn: false,
                badge: nil,
                isEnabled: game.canEraseSelection
            ) { game.eraseSelection() }

            ActionButton(
                title: "Notas",
                systemName: "pencil",
                isOn: game.notesMode,
                badge: game.notesMode ? "ON" : "OFF",
                isEnabled: game.state == .playing
            ) { game.toggleNotesMode() }
        }
    }
}

// MARK: - Componentes

private struct CircleIconButton: View {
    let systemName: String
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.impact(.light)
            action()
        } label: {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(Theme.accent)
                .frame(width: 42, height: 42)
                .background(Circle().fill(Theme.card))
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
    }
}

private struct ActionButton: View {
    let title: String
    let systemName: String
    let isOn: Bool
    let badge: String?
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: systemName)
                        .font(.system(size: 21, weight: .semibold))
                        .frame(width: 34, height: 28)

                    if let badge = badge {
                        Text(badge)
                            .font(.system(size: 9, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(isOn ? Theme.accent : Color.secondary.opacity(0.45)))
                            .offset(x: 12, y: -6)
                    }
                }
                Text(title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
            }
            .foregroundColor(isOn ? Theme.accent : Color.primary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isOn ? Theme.accent.opacity(0.14) : Theme.card)
            )
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
    }
}

private struct LoadingCard: View {
    let difficulty: Difficulty

    var body: some View {
        VStack(spacing: 14) {
            ProgressView()
                .scaleEffect(1.3)
            Text("Generando sudoku…")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
            Text("\(difficulty.title) · solución única garantizada")
                .font(.system(size: 13, design: .rounded))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.boardBackground)
        )
    }
}
