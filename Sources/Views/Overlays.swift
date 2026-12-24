import SwiftUI

// MARK: - Pausa

struct PauseOverlay: View {
    @EnvironmentObject private var game: GameViewModel
    let onExit: () -> Void

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            VStack(spacing: 20) {
                Image(systemName: "pause.circle.fill")
                    .font(.system(size: 76))
                    .foregroundColor(Theme.accent)

                Text("Partida en pausa")
                    .font(.system(size: 28, weight: .bold, design: .rounded))

                Text("El tablero está oculto mientras el tiempo está detenido.")
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)

                PrimaryButton(title: "Continuar", systemName: "play.fill") {
                    game.resume()
                }
                .padding(.top, 8)

                SecondaryButton(title: "Salir al menú", systemName: "house.fill", action: onExit)
            }
            .padding(32)
        }
    }
}

// MARK: - Victoria / derrota

struct ResultOverlay: View {
    @EnvironmentObject private var game: GameViewModel
    @State private var appeared = false

    private var isWin: Bool { game.state == .won }

    private var title: String {
        switch game.state {
        case .won: return "¡Sudoku completado!"
        case .lost(.mistakes): return "Demasiados fallos"
        case .lost(.time): return "¡Se acabó el tiempo!"
        default: return ""
        }
    }

    private var message: String {
        switch game.state {
        case .won:
            return game.summary?.isNewRecord == true ? "¡Nuevo récord personal!" : "Gran partida. ¿Vamos a por otra?"
        case .lost(.mistakes):
            let limit = game.maxMistakes
            return limit == 1
                ? "Has agotado tu única vida (1 fallo)."
                : "Has llegado al límite de \(limit) fallos."
        case .lost(.time):
            return "El cronómetro llegó a cero antes de terminar."
        default:
            return ""
        }
    }

    private var iconName: String {
        switch game.state {
        case .won: return "trophy.fill"
        case .lost(.time): return "timer"
        default: return "xmark.octagon.fill"
        }
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()

            if isWin {
                ConfettiView()
                    .ignoresSafeArea()
            }

            VStack(spacing: 16) {
                Image(systemName: iconName)
                    .font(.system(size: 58))
                    .foregroundColor(isWin ? Color(hex: 0xFFB020) : Theme.danger)

                Text(title)
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)

                Text(message)
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)

                HStack(spacing: 10) {
                    StatTile(title: "Tiempo", value: (game.summary?.time ?? 0).clock)
                    StatTile(title: "Fallos", value: "\(game.summary?.mistakes ?? 0)")
                    StatTile(title: "Nivel", value: game.difficulty.title)
                }

                if isWin, let best = game.summary?.bestTime {
                    Text("Mejor tiempo en \(game.difficulty.title): \(best.clock)")
                        .font(.system(size: 13, weight: .medium, design: .rounded))
                        .foregroundColor(.secondary)
                }

                if isWin && game.difficulty == .impossible {
                    SecretCodeRewardBanner()
                }

                VStack(spacing: 10) {
                    PrimaryButton(title: "Nueva partida", systemName: "arrow.clockwise") {
                        game.newGame()
                    }
                    if !isWin {
                        SecondaryButton(title: "Reintentar este tablero", systemName: "arrow.uturn.backward.circle") {
                            game.restartPuzzle()
                        }
                    }
                    SecondaryButton(title: "Menú principal", systemName: "house.fill") {
                        game.exitToMenu()
                    }
                }
                .padding(.top, 6)
            }
            .padding(24)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Theme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .stroke(Theme.cardBorder, lineWidth: 1)
                    )
            )
            .padding(.horizontal, 24)
            .scaleEffect(appeared ? 1 : 0.85)
            .opacity(appeared ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                appeared = true
            }
        }
    }
}

private struct SecretCodeRewardBanner: View {
    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "key.fill")
                    .font(.system(size: 13, weight: .bold))
                Text("NIVEL SECRETO DESBLOQUEABLE")
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .tracking(0.6)
            }
            .foregroundColor(Difficulty.impossible.tint)

            Text("Código: \(SecretLevelStore.requiredCode)")
                .font(.system(size: 22, weight: .heavy, design: .monospaced))
                .foregroundColor(.primary)

            Text("Introdúcelo en el menú principal para desbloquear Mega Imposible.")
                .font(.system(size: 12, design: .rounded))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Difficulty.impossible.tint.opacity(0.10))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Difficulty.impossible.tint.opacity(0.35), lineWidth: 1.2)
                )
        )
    }
}

private struct StatTile: View {
    let title: String
    let value: String

    var body: some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .monospacedDigit()
            Text(title)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.accent.opacity(0.10))
        )
    }
}

// MARK: - Confeti

struct ConfettiView: View {
    private struct Piece: Identifiable {
        let id = UUID()
        let x: CGFloat
        let delay: Double
        let duration: Double
        let size: CGFloat
        let color: Color
        let spin: Double
    }

    @State private var fall = false
    @State private var pieces: [Piece] = ConfettiView.makePieces()

    private static func makePieces() -> [Piece] {
        let colors: [Color] = [
            Theme.accent,
            Color(hex: 0xFF3B30),
            Color(hex: 0xFFCC00),
            Color(hex: 0x34C759),
            Color(hex: 0xFF9500),
            Color(hex: 0xAF52DE)
        ]
        return (0..<44).map { _ in
            Piece(
                x: CGFloat.random(in: 0...1),
                delay: Double.random(in: 0...0.7),
                duration: Double.random(in: 1.8...3.2),
                size: CGFloat.random(in: 6...11),
                color: colors.randomElement() ?? Theme.accent,
                spin: Double.random(in: 180...720)
            )
        }
    }

    var body: some View {
        GeometryReader { geo in
            ForEach(pieces) { piece in
                RoundedRectangle(cornerRadius: 2)
                    .fill(piece.color)
                    .frame(width: piece.size, height: piece.size * 1.6)
                    .rotationEffect(.degrees(fall ? piece.spin : 0))
                    .position(
                        x: piece.x * geo.size.width,
                        y: fall ? geo.size.height + 40 : -30
                    )
                    .animation(.easeIn(duration: piece.duration).delay(piece.delay), value: fall)
            }
        }
        .allowsHitTesting(false)
        .onAppear { fall = true }
    }
}
