import SwiftUI

struct GameView: View {
    @EnvironmentObject private var game: GameViewModel
    @Environment(\.scenePhase) private var scenePhase

    @State private var boardFrame: CGRect = .zero
    @State private var draggedDigit: Int?
    @State private var dragLocation: CGPoint = .zero
    @State private var hoveredCellIndex: Int?

    var body: some View {
        ZStack {
            VStack(spacing: 14) {
                topBar
                infoBar
                boardArea
                actionBar
                NumberPadView(
                    draggedDigit: draggedDigit,
                    onDragChanged: handleDragChanged,
                    onDragEnded: handleDragEnded
                )
            }
            .padding(.horizontal, 14)
            .padding(.top, 6)
            .padding(.bottom, 10)

            if let digit = draggedDigit {
                let isValidHover = hoveredCellIndex.map { game.canDrop(at: $0) } ?? false
                DraggedDigitChip(
                    digit: digit,
                    notesMode: game.notesMode,
                    isOverValidCell: isValidHover
                )
                .position(x: dragLocation.x, y: max(40, dragLocation.y - 54))
                .allowsHitTesting(false)
            }

            if game.state == .paused {
                PauseOverlay(onExit: { game.exitToMenu() })
                    .transition(.opacity)
            }

            if game.isFinished && !game.showingCompletionAd {
                ResultOverlay()
                    .transition(.opacity)
            }

            if game.showingCompletionAd {
                CompletionAdOverlay(message: game.completionAdMessage) {
                    game.dismissCompletionAd()
                }
                .transition(.opacity)
            }
        }
        .coordinateSpace(name: "GameSpace")
        .onPreferenceChange(BoardFramePreferenceKey.self) { boardFrame = $0 }
        .animation(.easeInOut(duration: 0.25), value: game.state)
        .animation(.easeInOut(duration: 0.25), value: game.showingCompletionAd)
        .onChange(of: scenePhase) { phase in
            if phase != .active { game.handleSceneInactive() }
        }
        .onChange(of: game.state) { newState in
            if newState != .playing {
                draggedDigit = nil
                hoveredCellIndex = nil
            }
        }
    }

    // MARK: Arrastrar y soltar

    private func handleDragChanged(digit: Int, location: CGPoint) {
        draggedDigit = digit
        dragLocation = location
        let nextIndex = cellIndex(at: location)
        if nextIndex != hoveredCellIndex {
            hoveredCellIndex = nextIndex
            if let idx = nextIndex, game.canDrop(at: idx) {
                Haptics.selection()
            }
        }
    }

    private func handleDragEnded(digit: Int, location: CGPoint) {
        if let target = cellIndex(at: location), game.canDrop(at: target) {
            game.dropDigit(digit, at: target)
        }
        draggedDigit = nil
        hoveredCellIndex = nil
    }

    private func cellIndex(at point: CGPoint) -> Int? {
        guard boardFrame.width > 0, boardFrame.height > 0 else { return nil }
        // Desplazamiento ligero hacia arriba para que la yema del dedo no tape la casilla objetivo.
        var target = CGPoint(x: point.x, y: point.y - 14)
        if boardFrame.contains(point) && target.y < boardFrame.minY {
            target.y = boardFrame.minY + 1
        }
        guard boardFrame.contains(target) else { return nil }
        let col = min(8, max(0, Int((target.x - boardFrame.minX) / (boardFrame.width / 9))))
        let row = min(8, max(0, Int((target.y - boardFrame.minY) / (boardFrame.height / 9))))
        return row * 9 + col
    }

    // MARK: Barra superior

    private var topBar: some View {
        HStack {
            CircleIconButton(systemName: "chevron.left", isEnabled: true) {
                requestExit()
            }
            Spacer()
            HStack(spacing: 8) {
                Circle()
                    .fill(game.difficulty.tint)
                    .frame(width: 9, height: 9)
                VStack(alignment: .leading, spacing: 1) {
                    Text(game.difficulty.title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    Text(game.mode.title)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(Theme.card)
                    .overlay(Capsule().stroke(Theme.cardBorder, lineWidth: 1))
            )
            Spacer()
            CircleIconButton(systemName: "pause.fill", isEnabled: game.state == .playing) {
                game.pause()
            }
        }
    }

    private func requestExit() {
        game.exitToMenu()
    }

    // MARK: Fallos y tiempo

    private var infoBar: some View {
        HStack {
            HStack(spacing: 7) {
                if game.limitMistakes {
                    HStack(spacing: 4) {
                        ForEach(0..<GameViewModel.maxMistakes, id: \.self) { idx in
                            Circle()
                                .fill(idx < game.mistakes ? Theme.danger : Theme.cardBorder)
                                .frame(width: 8, height: 8)
                        }
                    }
                } else {
                    Image(systemName: "xmark.octagon.fill")
                        .font(.system(size: 13))
                }
                Text("Fallos \(game.mistakesText)")
                    .monospacedDigit()
            }
            .foregroundColor(game.mistakes > 0 ? Theme.danger : Color.secondary)
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(Theme.card)
                    .overlay(Capsule().stroke(Theme.cardBorder, lineWidth: 1))
            )

            Spacer()

            if game.mode == .timed {
                HStack(spacing: 6) {
                    Image(systemName: "timer")
                    Text(game.remainingTime.clock)
                        .monospacedDigit()
                }
                .foregroundColor(game.remainingTime <= 30 ? Theme.danger : Color.primary)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(Theme.card)
                        .overlay(Capsule().stroke(Theme.cardBorder, lineWidth: 1))
                )
            } else if game.showTimer {
                HStack(spacing: 6) {
                    Image(systemName: "clock")
                    Text(game.elapsed.clock)
                        .monospacedDigit()
                }
                .foregroundColor(Color.secondary)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(Theme.card)
                        .overlay(Capsule().stroke(Theme.cardBorder, lineWidth: 1))
                )
            }
        }
        .font(.system(size: 13, weight: .semibold, design: .rounded))
        .padding(.horizontal, 2)
    }

    // MARK: Tablero

    private var boardArea: some View {
        ZStack {
            if game.cells.count == 81 {
                BoardView(dropTargetIndex: hoveredCellIndex, draggedDigit: draggedDigit)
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
                .background(
                    Circle()
                        .fill(Theme.card)
                        .overlay(Circle().stroke(Theme.cardBorder, lineWidth: 1))
                )
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.4)
    }
}

private struct DraggedDigitChip: View {
    let digit: Int
    let notesMode: Bool
    let isOverValidCell: Bool

    var body: some View {
        Text("\(digit)")
            .font(.system(size: notesMode ? 22 : 28, weight: .bold, design: .rounded))
            .foregroundColor(.white)
            .frame(width: 54, height: 54)
            .background(
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .fill(Theme.accent.opacity(isOverValidCell ? 1.0 : 0.88))
                    .overlay(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .stroke(Color.white.opacity(notesMode ? 0.9 : 0.35),
                                    style: notesMode ? StrokeStyle(lineWidth: 2, dash: [4, 3]) : StrokeStyle(lineWidth: 1.2))
                    )
            )
            .scaleEffect(isOverValidCell ? 1.08 : 0.98)
            .shadow(color: Theme.accent.opacity(isOverValidCell ? 0.42 : 0.24), radius: 12, y: 6)
            .animation(.spring(response: 0.2, dampingFraction: 0.7), value: isOverValidCell)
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
                    .fill(isOn ? Theme.accent.opacity(0.12) : Theme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(isOn ? Theme.accent.opacity(0.35) : Theme.cardBorder, lineWidth: 1)
                    )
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
