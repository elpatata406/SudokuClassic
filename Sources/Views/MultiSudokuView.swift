import SwiftUI

struct MultiSudokuTabView: View {
    @EnvironmentObject private var game: MultiGameViewModel

    var body: some View {
        ZStack {
            if game.isInGame {
                MultiGameView()
                    .transition(.move(edge: .trailing))
            } else {
                MultiHomeView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: game.isInGame)
    }
}

// MARK: - Portada del modo Multi-Sudoku / Samurai

private struct MultiHomeView: View {
    @EnvironmentObject private var game: MultiGameViewModel
    @AppStorage("setting.multiVariant") private var variantRaw = MultiVariant.superSamurai13.rawValue
    @AppStorage("setting.multiDifficulty") private var difficultyRaw = MultiDifficulty.medium.rawValue
    @AppStorage("setting.multiLimitMistakes") private var limitMistakes = true
    @AppStorage("setting.multiShowTimer") private var showTimer = true

    private var selectedVariant: MultiVariant {
        MultiVariant(rawValue: variantRaw) ?? .superSamurai13
    }

    private var selectedDifficulty: MultiDifficulty {
        MultiDifficulty(rawValue: difficultyRaw) ?? .medium
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                header

                if let saved = game.savedPreview, saved.isValid {
                    resumeCard(saved: saved)
                }

                variantSection
                difficultySection
                optionsSection
                playButton
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 110) // espacio para la barra Liquid Glass flotante
        }
        .onAppear {
            game.prewarm(variant: selectedVariant, difficulty: selectedDifficulty)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(hex: 0x7B2FF7).opacity(0.16))
                    .frame(width: 48, height: 48)
                Image(systemName: "square.on.square.fill")
                    .font(.system(size: 21, weight: .bold))
                    .foregroundColor(Color(hex: 0x7B2FF7))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Samurai Multi-Grid")
                    .font(.system(size: 29, weight: .heavy, design: .rounded))
                Text("Cuadrículas 9×9 entrelazadas")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
    }

    private func resumeCard(saved: SavedMultiGame) -> some View {
        let total = MultiSudokuLayout.layout(for: saved.variant).uniqueCellCount
        return VStack(alignment: .leading, spacing: 10) {
            Text("PARTIDA GUARDADA")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.secondary)
                .tracking(0.8)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(saved.variant.title) · \(saved.difficulty.title)")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    Text("\(saved.elapsed.clock) · \(saved.filledCount)/\(total) casillas")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundColor(.secondary)
                        .monospacedDigit()
                }
                Spacer()
                Button {
                    Haptics.impact(.medium)
                    game.resumeSavedGame()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill")
                        Text("Reanudar")
                    }
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(Theme.accent))
                }
                .buttonStyle(PressableButtonStyle())
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Theme.accent.opacity(0.32), lineWidth: 1.5)
                    )
            )
        }
    }

    private var variantSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("FORMATO")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.secondary)
                .tracking(0.8)

            VStack(spacing: 10) {
                ForEach(MultiVariant.allCases) { item in
                    let isSelected = item == selectedVariant
                    Button {
                        Haptics.selection()
                        variantRaw = item.rawValue
                        game.prewarm(variant: item, difficulty: selectedDifficulty)
                    } label: {
                        HStack(spacing: 14) {
                            SamuraiMiniEmblem(variant: item)
                                .frame(width: 56, height: 56)

                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.title)
                                    .font(.system(size: 17, weight: .bold, design: .rounded))
                                    .foregroundColor(.primary)
                                Text(item.badge)
                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                    .foregroundColor(Color(hex: 0x7B2FF7))
                                Text(item.subtitle)
                                    .font(.system(size: 12, design: .rounded))
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 22))
                                .foregroundColor(isSelected ? Color(hex: 0x7B2FF7) : Color.secondary.opacity(0.4))
                        }
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(Theme.card)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(isSelected ? Color(hex: 0x7B2FF7) : Theme.cardBorder, lineWidth: isSelected ? 2 : 1)
                        )
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
        }
    }

    private var difficultySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("DIFICULTAD")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.secondary)
                .tracking(0.8)

            HStack(spacing: 10) {
                ForEach(MultiDifficulty.allCases) { item in
                    let isSelected = item == selectedDifficulty
                    Button {
                        Haptics.selection()
                        difficultyRaw = item.rawValue
                        game.prewarm(variant: selectedVariant, difficulty: item)
                    } label: {
                        VStack(spacing: 3) {
                            Text(item.title)
                                .font(.system(size: 15, weight: .bold, design: .rounded))
                            Text(limitMistakes ? "\(item.maxMistakes) fallos" : "∞ vidas")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .opacity(0.8)
                        }
                        .foregroundColor(isSelected ? .white : .primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(isSelected ? Theme.accent : Theme.card)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(isSelected ? Color.clear : Theme.cardBorder, lineWidth: 1)
                                )
                        )
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
        }
    }

    private var optionsSection: some View {
        let unlimitedBinding = Binding<Bool>(
            get: { !limitMistakes },
            set: { limitMistakes = !$0 }
        )
        return VStack(alignment: .leading, spacing: 10) {
            Text("OPCIONES")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.secondary)
                .tracking(0.8)

            VStack(spacing: 0) {
                Toggle(isOn: unlimitedBinding) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Vidas ilimitadas")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                        Text(limitMistakes
                             ? "Límite actual: \(selectedDifficulty.maxMistakes) fallos"
                             : "Juega sin límite de errores")
                            .font(.system(size: 12, design: .rounded))
                            .foregroundColor(.secondary)
                    }
                }

                Divider().padding(.vertical, 10)

                Toggle(isOn: $showTimer) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Mostrar cronómetro")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                        Text("Ocúltalo para jugar sin presión de tiempo")
                            .font(.system(size: 12, design: .rounded))
                            .foregroundColor(.secondary)
                    }
                }
            }
            .tint(Theme.accent)
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Theme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Theme.cardBorder, lineWidth: 1)
                    )
            )
        }
    }

    private var playButton: some View {
        Button {
            Haptics.impact(.medium)
            game.startGame(
                variant: selectedVariant,
                difficulty: selectedDifficulty,
                limitMistakes: limitMistakes,
                showTimer: showTimer
            )
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "play.fill")
                Text("Jugar · \(selectedVariant.title)")
            }
            .font(.system(size: 18, weight: .bold, design: .rounded))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(Capsule().fill(Theme.accent))
            .shadow(color: Theme.accent.opacity(0.32), radius: 10, y: 5)
        }
        .buttonStyle(PressableButtonStyle())
        .padding(.top, 4)
    }
}

private struct SamuraiMiniEmblem: View {
    let variant: MultiVariant

    var body: some View {
        Canvas { context, size in
            let layout = MultiSudokuLayout.layout(for: variant)
            let s = min(size.width, size.height)
            let cell = s / CGFloat(layout.canvasSize)

            context.fill(
                Path(CGRect(origin: .zero, size: size)),
                with: .color(Color.secondary.opacity(0.12))
            )

            for i in 0..<layout.uniqueCellCount {
                let coord = layout.cellCoords[i]
                let overlap = layout.cellOverlapCount[i] > 1
                let rect = CGRect(
                    x: CGFloat(coord.col) * cell,
                    y: CGFloat(coord.row) * cell,
                    width: cell + 0.3,
                    height: cell + 0.3
                )
                context.fill(
                    Path(rect),
                    with: .color(overlap ? Color(hex: 0x7B2FF7).opacity(0.72) : Theme.card)
                )
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Theme.cardBorder, lineWidth: 1)
        )
    }
}

// MARK: - Vista de partida Multi-Sudoku / Samurai

private struct MultiGameView: View {
    @EnvironmentObject private var game: MultiGameViewModel
    @Environment(\.scenePhase) private var scenePhase

    @State private var scale: CGFloat = 1.0
    @State private var baseScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var baseOffset: CGSize = .zero

    private let minScale: CGFloat = 1.0
    private var maxScale: CGFloat {
        game.variant == .superSamurai13 ? 5.2 : 3.8
    }

    var body: some View {
        ZStack {
            VStack(spacing: 10) {
                topBar
                infoBar
                boardContainer
                zoomAndActionBar
                MultiNumberPadView()
            }
            .padding(.horizontal, 12)
            .padding(.top, 4)
            .padding(.bottom, 10)

            if game.state == .paused {
                multiPauseOverlay
            }
            if game.isFinished {
                multiResultOverlay
            }
        }
        .onChange(of: scenePhase) { phase in
            if phase != .active { game.handleSceneInactive() }
        }
        .onChange(of: game.state) { newState in
            if newState == .loading {
                resetZoom(animated: false)
            }
        }
    }

    private var topBar: some View {
        HStack {
            Button {
                Haptics.impact(.light)
                game.exitToMenu()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Theme.accent)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.card).overlay(Circle().stroke(Theme.cardBorder, lineWidth: 1)))
            }
            .buttonStyle(PressableButtonStyle())

            Spacer()

            VStack(spacing: 1) {
                Text(game.variant.title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                Text("\(game.difficulty.title) · \(game.filledCount)/\(game.layout.uniqueCellCount)")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(.secondary)
                    .monospacedDigit()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
            .background(Capsule().fill(Theme.card).overlay(Capsule().stroke(Theme.cardBorder, lineWidth: 1)))

            Spacer()

            Button {
                Haptics.impact(.light)
                game.pause()
            } label: {
                Image(systemName: "pause.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Theme.accent)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(Theme.card).overlay(Circle().stroke(Theme.cardBorder, lineWidth: 1)))
            }
            .buttonStyle(PressableButtonStyle())
            .disabled(game.state != .playing)
        }
    }

    private var infoBar: some View {
        HStack {
            HStack(spacing: 5) {
                Image(systemName: game.limitMistakes ? "exclamationmark.triangle.fill" : "infinity")
                    .font(.system(size: 11))
                Text(game.limitMistakes ? "Fallos \(game.mistakesText)" : "Fallos \(game.mistakesText) · ∞")
                    .monospacedDigit()
            }
            .foregroundColor(game.mistakes > 0 ? Theme.danger : .secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(Theme.card).overlay(Capsule().stroke(Theme.cardBorder, lineWidth: 1)))

            Spacer()

            if game.showTimer {
                HStack(spacing: 5) {
                    Image(systemName: "clock")
                        .font(.system(size: 11))
                    Text(game.elapsed.clock)
                        .monospacedDigit()
                }
                .foregroundColor(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(Theme.card).overlay(Capsule().stroke(Theme.cardBorder, lineWidth: 1)))
            }
        }
        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
    }

    private var boardContainer: some View {
        GeometryReader { geo in
            let side = max(1, min(geo.size.width, geo.size.height))
            let layout = game.layout

            ZStack {
                if game.cells.count == layout.uniqueCellCount {
                    MultiBoardCanvas(
                        layout: layout,
                        cells: game.cells,
                        selectedCellID: game.selectedCellID,
                        activeDigit: game.activeDigit,
                        wrongCheck: { game.isWrong($0) },
                        scale: scale,
                        offset: offset
                    )
                    .frame(width: side, height: side)
                    .background(Theme.background)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Theme.cardBorder, lineWidth: 1.2)
                    )
                    .contentShape(Rectangle())
                    .gesture(
                        SpatialTapGesture().onEnded { value in
                            if let cellID = hitTest(point: value.location, side: side, layout: layout) {
                                game.selectCell(cellID)
                            }
                        }
                    )
                    .simultaneousGesture(
                        MagnificationGesture()
                            .onChanged { value in
                                let next = min(maxScale, max(minScale, baseScale * value))
                                scale = next
                                offset = clampedOffset(offset, side: side, scale: next)
                            }
                            .onEnded { _ in
                                baseScale = scale
                                baseOffset = offset
                                if scale <= 1.02 {
                                    resetZoom(animated: true)
                                }
                            }
                    )
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 6)
                            .onChanged { value in
                                guard scale > 1.01 else { return }
                                let proposed = CGSize(
                                    width: baseOffset.width + value.translation.width,
                                    height: baseOffset.height + value.translation.height
                                )
                                offset = clampedOffset(proposed, side: side, scale: scale)
                            }
                            .onEnded { _ in
                                baseOffset = offset
                            }
                    )
                    .opacity(game.state == .paused ? 0 : 1)
                }

                if game.state == .loading {
                    VStack(spacing: 12) {
                        ProgressView().scaleEffect(1.25)
                        Text("Preparando \(game.variant.title)…")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                        Text("Validando solapamientos entre tableros")
                            .font(.system(size: 12.5, design: .rounded))
                            .foregroundColor(.secondary)
                    }
                    .frame(width: side, height: side)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Theme.boardBackground)
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: .infinity)
    }

    private func hitTest(point: CGPoint, side: CGFloat, layout: MultiSudokuLayout) -> Int? {
        let bx = (point.x - side * 0.5 - offset.width) / scale + side * 0.5
        let by = (point.y - side * 0.5 - offset.height) / scale + side * 0.5
        guard bx >= 0, bx < side, by >= 0, by < side else { return nil }
        let n = layout.canvasSize
        let cellSize = side / CGFloat(n)
        let col = min(n - 1, max(0, Int(bx / cellSize)))
        let row = min(n - 1, max(0, Int(by / cellSize)))
        return layout.cellID(row: row, col: col)
    }

    private func clampedOffset(_ raw: CGSize, side: CGFloat, scale: CGFloat) -> CGSize {
        let maxShift = max(0, (side * scale - side) * 0.5)
        return CGSize(
            width: min(maxShift, max(-maxShift, raw.width)),
            height: min(maxShift, max(-maxShift, raw.height))
        )
    }

    private func setZoom(_ target: CGFloat, side: CGFloat = 340) {
        let clamped = min(maxScale, max(minScale, target))
        withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
            scale = clamped
            baseScale = clamped
            offset = clampedOffset(offset, side: side, scale: clamped)
            baseOffset = offset
        }
    }

    private func resetZoom(animated: Bool) {
        if animated {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                scale = 1.0
                baseScale = 1.0
                offset = .zero
                baseOffset = .zero
            }
        } else {
            scale = 1.0
            baseScale = 1.0
            offset = .zero
            baseOffset = .zero
        }
    }

    private var zoomAndActionBar: some View {
        HStack(spacing: 6) {
            HStack(spacing: 4) {
                Button { setZoom(scale - 0.7) } label: {
                    Image(systemName: "minus.magnifyingglass")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 28, height: 32)
                }
                .disabled(scale <= minScale + 0.01)

                Button { resetZoom(animated: true) } label: {
                    Text("\(Int(round(scale * 100)))%")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .frame(minWidth: 38, minHeight: 32)
                }

                Button { setZoom(scale + 0.7) } label: {
                    Image(systemName: "plus.magnifyingglass")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 28, height: 32)
                }
                .disabled(scale >= maxScale - 0.01)
            }
            .foregroundColor(Theme.accent)
            .padding(.horizontal, 4)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Theme.card)
                    .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).stroke(Theme.cardBorder, lineWidth: 1))
            )

            Spacer(minLength: 4)

            compactActionButton(icon: "arrow.uturn.backward", label: "Desh.", isOn: false, enabled: game.canUndo) {
                game.undo()
            }
            compactActionButton(icon: "eraser.fill", label: "Borrar", isOn: false, enabled: game.canEraseSelection) {
                game.eraseSelection()
            }
            compactActionButton(icon: "pencil", label: "Notas", isOn: game.notesMode, enabled: game.state == .playing) {
                game.toggleNotesMode()
            }
        }
    }

    private func compactActionButton(
        icon: String,
        label: String,
        isOn: Bool,
        enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                Text(label)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
            }
            .foregroundColor(isOn ? Theme.accent : .primary)
            .padding(.horizontal, 10)
            .frame(height: 34)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(isOn ? Theme.accent.opacity(0.14) : Theme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(isOn ? Theme.accent.opacity(0.4) : Theme.cardBorder, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.42)
    }

    private var multiPauseOverlay: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "pause.circle.fill")
                    .font(.system(size: 68))
                    .foregroundColor(Theme.accent)
                Text("\(game.variant.title) en pausa")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                PrimaryButton(title: "Continuar", systemName: "play.fill") {
                    game.resume()
                }
                SecondaryButton(title: "Volver al menú", systemName: "house.fill") {
                    game.exitToMenu()
                }
            }
            .padding(32)
        }
    }

    private var multiResultOverlay: some View {
        let won = game.state == .won
        return ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: won ? "trophy.fill" : "xmark.octagon.fill")
                    .font(.system(size: 56))
                    .foregroundColor(won ? Color(hex: 0xFFB020) : Theme.danger)
                Text(won ? "¡\(game.variant.title) completado!" : "Demasiados fallos")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                Text(won
                     ? "Tiempo: \(game.elapsed.clock) · Fallos: \(game.mistakes)"
                     : "Has llegado al límite de \(game.maxMistakes) fallos.")
                    .font(.system(size: 14.5, design: .rounded))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                PrimaryButton(title: "Nueva partida", systemName: "arrow.clockwise") {
                    game.newGame()
                }
                if !won {
                    SecondaryButton(title: "Reintentar tablero", systemName: "arrow.uturn.backward.circle") {
                        game.restartPuzzle()
                    }
                }
                SecondaryButton(title: "Menú Samurai", systemName: "house.fill") {
                    game.exitToMenu()
                }
            }
            .padding(24)
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(Theme.card)
                    .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(Theme.cardBorder, lineWidth: 1))
            )
            .padding(.horizontal, 24)
        }
    }
}

// MARK: - Canvas vectorial Multi-Sudoku (60/120 FPS)

private struct MultiBoardCanvas: View {
    @Environment(\.colorScheme) private var colorScheme

    let layout: MultiSudokuLayout
    let cells: [MultiCell]
    let selectedCellID: Int?
    let activeDigit: Int?
    let wrongCheck: (Int) -> Bool
    let scale: CGFloat
    let offset: CGSize

    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            let cellSize = side / CGFloat(layout.canvasSize)

            context.translateBy(x: side * 0.5 + offset.width, y: side * 0.5 + offset.height)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -side * 0.5, y: -side * 0.5)

            let voidColor = colorScheme == .dark ? Color(hex: 0x0B0D13) : Color(hex: 0x262936)
            context.fill(Path(CGRect(x: 0, y: 0, width: side, height: side)), with: .color(voidColor))

            let normalBg = Theme.boardBackground
            let overlapBg = colorScheme == .dark ? Color(hex: 0x251F3B) : Color(hex: 0xF1EBFF)
            let relatedTint = Theme.accent.opacity(colorScheme == .dark ? 0.16 : 0.10)
            let sameTint = Theme.accent.opacity(colorScheme == .dark ? 0.36 : 0.24)
            let selectedTint = Theme.accent.opacity(colorScheme == .dark ? 0.50 : 0.32)
            let wrongTint = Theme.danger.opacity(colorScheme == .dark ? 0.30 : 0.20)

            let relatedSet: Set<Int> = selectedCellID.map { Set(layout.peers[$0]) } ?? []

            // 1) Fondos de cada casilla activa
            for cid in 0..<layout.uniqueCellCount {
                let coord = layout.cellCoords[cid]
                let rect = CGRect(
                    x: CGFloat(coord.col) * cellSize,
                    y: CGFloat(coord.row) * cellSize,
                    width: cellSize,
                    height: cellSize
                )
                let base = layout.cellOverlapCount[cid] > 1 ? overlapBg : normalBg
                context.fill(Path(rect), with: .color(base))

                if selectedCellID == cid {
                    context.fill(Path(rect), with: .color(selectedTint))
                } else if wrongCheck(cid) {
                    context.fill(Path(rect), with: .color(wrongTint))
                } else if let active = activeDigit, cells[cid].value == active {
                    context.fill(Path(rect), with: .color(sameTint))
                } else if relatedSet.contains(cid) {
                    context.fill(Path(rect), with: .color(relatedTint))
                }
            }

            // 2) Líneas finas y gruesas por cada subtablero 9×9
            let thinWidth = max(0.35, 0.55 / scale)
            let thickWidth = max(1.0, 1.7 / scale)
            var thinPath = Path()
            var thickPath = Path()

            for origin in layout.gridOrigins {
                let ox = CGFloat(origin.col) * cellSize
                let oy = CGFloat(origin.row) * cellSize
                let gridSpan = 9.0 * cellSize

                for i in 0...9 {
                    let delta = CGFloat(i) * cellSize
                    let isThick = (i % 3 == 0)
                    if isThick {
                        thickPath.move(to: CGPoint(x: ox + delta, y: oy))
                        thickPath.addLine(to: CGPoint(x: ox + delta, y: oy + gridSpan))
                        thickPath.move(to: CGPoint(x: ox, y: oy + delta))
                        thickPath.addLine(to: CGPoint(x: ox + gridSpan, y: oy + delta))
                    } else {
                        thinPath.move(to: CGPoint(x: ox + delta, y: oy))
                        thinPath.addLine(to: CGPoint(x: ox + delta, y: oy + gridSpan))
                        thinPath.move(to: CGPoint(x: ox, y: oy + delta))
                        thinPath.addLine(to: CGPoint(x: ox + gridSpan, y: oy + delta))
                    }
                }
            }
            context.stroke(thinPath, with: .color(Theme.gridThin), lineWidth: thinWidth)
            context.stroke(thickPath, with: .color(Theme.gridThick), lineWidth: thickWidth)

            // 3) Números y mini-notas cuando hay zoom suficiente
            let fontSize = cellSize * 0.60
            let showNotes = cellSize * scale >= 24

            for cid in 0..<layout.uniqueCellCount {
                let cell = cells[cid]
                let coord = layout.cellCoords[cid]
                let originX = CGFloat(coord.col) * cellSize
                let originY = CGFloat(coord.row) * cellSize
                let center = CGPoint(x: originX + cellSize * 0.5, y: originY + cellSize * 0.5)

                if cell.value != 0 {
                    let color: Color
                    if wrongCheck(cid) {
                        color = Theme.danger
                    } else if cell.isGiven {
                        color = Theme.givenInk
                    } else {
                        color = Theme.accent
                    }
                    let txt = Text("\(cell.value)")
                        .font(.system(size: fontSize, weight: cell.isGiven ? .bold : .semibold, design: .rounded))
                        .foregroundColor(color)
                    context.draw(context.resolve(txt), at: center, anchor: .center)
                } else if showNotes && cell.notes != 0 {
                    let mini = cellSize / 3.0
                    let noteFont = Font.system(size: cellSize * 0.25, weight: .semibold, design: .rounded)
                    for d in 1...9 where cell.hasNote(d) {
                        let nr = (d - 1) / 3
                        let nc = (d - 1) % 3
                        let pt = CGPoint(
                            x: originX + (CGFloat(nc) + 0.5) * mini,
                            y: originY + (CGFloat(nr) + 0.5) * mini
                        )
                        let txt = Text("\(d)").font(noteFont).foregroundColor(.secondary)
                        context.draw(context.resolve(txt), at: pt, anchor: .center)
                    }
                }
            }
        }
    }
}

// MARK: - Teclado 1...9

private struct MultiNumberPadView: View {
    @EnvironmentObject private var game: MultiGameViewModel

    var body: some View {
        HStack(spacing: 5) {
            ForEach(1...9, id: \.self) { digit in
                let remaining = game.remainingCount(of: digit)
                let isSelected = game.activeDigit == digit
                let isComplete = game.state == .playing && remaining == 0

                Button {
                    game.inputDigit(digit)
                } label: {
                    VStack(spacing: 2) {
                        Text("\(digit)")
                            .font(.system(size: 23, weight: .bold, design: .rounded))
                        Text(remaining > 0 ? "\(remaining)" : " ")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .opacity(0.75)
                    }
                    .foregroundColor(isSelected ? .white : Theme.accent)
                    .frame(maxWidth: .infinity)
                    .frame(height: 60)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(isSelected ? Theme.accent : Theme.card)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(
                                game.notesMode ? Theme.accent.opacity(0.6) : (isSelected ? Color.clear : Theme.cardBorder),
                                style: game.notesMode
                                    ? StrokeStyle(lineWidth: 1.4, dash: [3.5, 3])
                                    : StrokeStyle(lineWidth: 1)
                            )
                    )
                    .opacity(isComplete ? 0.34 : 1.0)
                }
                .buttonStyle(PressableButtonStyle())
                .disabled(game.state != .playing)
                .accessibilityLabel("Número \(digit), quedan \(remaining)")
            }
        }
    }
}
