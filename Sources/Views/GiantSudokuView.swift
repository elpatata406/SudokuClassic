import SwiftUI

struct GiantSudokuTabView: View {
    @EnvironmentObject private var game: GiantGameViewModel

    var body: some View {
        ZStack {
            if game.isInGame {
                GiantGameView()
                    .transition(.move(edge: .trailing))
            } else {
                GiantHomeView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: game.isInGame)
    }
}

// MARK: - Portada del modo 25×25

private struct GiantHomeView: View {
    @EnvironmentObject private var game: GiantGameViewModel
    @AppStorage("setting.giantDifficulty") private var difficultyRaw = GiantDifficulty.easy.rawValue
    @AppStorage("setting.giantLimitMistakes") private var limitMistakes = true
    @AppStorage("setting.giantShowTimer") private var showTimer = true

    private var selectedDifficulty: GiantDifficulty {
        GiantDifficulty(rawValue: difficultyRaw) ?? .easy
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 22) {
                header

                if let saved = game.savedPreview, saved.isValid {
                    resumeCard(saved: saved)
                }

                previewBanner
                difficultySection
                optionsSection
                playButton
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 110) // espacio para la barra Liquid Glass flotante
        }
        .onAppear {
            game.prewarm(difficulty: selectedDifficulty)
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(hex: 0xFFB020).opacity(0.18))
                    .frame(width: 48, height: 48)
                Image(systemName: "grid")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(Color(hex: 0xD98A00))
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("Gigante 25×25")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                Text("25 bloques 5×5 · Números del 1 al 25")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(.secondary)
            }
            Spacer()
        }
    }

    private func resumeCard(saved: SavedGiantGame) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("PARTIDA GUARDADA")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.secondary)
                .tracking(0.8)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("25×25 · \(saved.difficulty.title)")
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    Text("\(saved.elapsed.clock) · \(saved.filledCount)/625 casillas")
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

    private var previewBanner: some View {
        HStack(spacing: 14) {
            GiantMiniEmblem()
                .frame(width: 72, height: 72)

            VStack(alignment: .leading, spacing: 5) {
                Text("Solución única + caché local")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                Text("Zoom táctil, desplazamiento fluido y teclado compacto 5×5 adaptado al iPhone. El siguiente tablero se pregenera en segundo plano.")
                    .font(.system(size: 12.5, design: .rounded))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Theme.card)
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Theme.cardBorder, lineWidth: 1)
                )
        )
    }

    private var difficultySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("DIFICULTAD")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundColor(.secondary)
                .tracking(0.8)

            VStack(spacing: 8) {
                ForEach(GiantDifficulty.allCases) { item in
                    let isSelected = item == selectedDifficulty
                    let tint = tintColor(for: item)
                    Button {
                        Haptics.selection()
                        difficultyRaw = item.rawValue
                        game.prewarm(difficulty: item)
                    } label: {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(tint)
                                .frame(width: 11, height: 11)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(item.title)
                                        .font(.system(size: 16, weight: .bold, design: .rounded))
                                        .foregroundColor(.primary)
                                    Text(limitMistakes
                                         ? "~\(item.targetClues) pistas · \(item.maxMistakes) fallos"
                                         : "~\(item.targetClues) pistas · ∞ vidas")
                                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                                        .foregroundColor(.secondary)
                                }
                                Text(item.subtitle)
                                    .font(.system(size: 12.5, design: .rounded))
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                                .font(.system(size: 21))
                                .foregroundColor(isSelected ? tint : Color.secondary.opacity(0.4))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Theme.card)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(isSelected ? tint : Theme.cardBorder, lineWidth: isSelected ? 2 : 1)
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
                difficulty: selectedDifficulty,
                limitMistakes: limitMistakes,
                showTimer: showTimer
            )
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "play.fill")
                Text("Jugar 25×25 · \(selectedDifficulty.title)")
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

    private func tintColor(for difficulty: GiantDifficulty) -> Color {
        switch difficulty {
        case .easy: return Color(hex: 0x34C759)
        case .medium: return Color(hex: 0xFFB020)
        case .hard: return Color(hex: 0xFF3B30)
        }
    }
}

private struct GiantMiniEmblem: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let cream = colorScheme == .dark ? Color(hex: 0x2F2B1A) : Color(hex: 0xFFF5B8)
        let white = colorScheme == .dark ? Color(hex: 0x1A1E29) : Color.white
        VStack(spacing: 1) {
            ForEach(0..<5, id: \.self) { r in
                HStack(spacing: 1) {
                    ForEach(0..<5, id: \.self) { c in
                        Rectangle()
                            .fill((r + c) % 2 == 0 ? cream : white)
                    }
                }
            }
        }
        .padding(2)
        .background(Theme.gridThick)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

// MARK: - Vista de partida 25×25

private struct GiantGameView: View {
    @EnvironmentObject private var game: GiantGameViewModel
    @Environment(\.scenePhase) private var scenePhase

    @State private var scale: CGFloat = 1.0
    @State private var baseScale: CGFloat = 1.0
    @State private var offset: CGSize = .zero
    @State private var baseOffset: CGSize = .zero

    private let minScale: CGFloat = 1.0
    private let maxScale: CGFloat = 4.6

    var body: some View {
        ZStack {
            VStack(spacing: 8) {
                topBar
                infoBar
                boardContainer
                zoomAndActionBar
                GiantNumberPadView()
            }
            .padding(.horizontal, 10)
            .padding(.top, 4)
            .padding(.bottom, 8)

            if game.state == .paused {
                giantPauseOverlay
            }
            if game.isFinished {
                giantResultOverlay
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
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Theme.card).overlay(Circle().stroke(Theme.cardBorder, lineWidth: 1)))
            }
            .buttonStyle(PressableButtonStyle())

            Spacer()

            VStack(spacing: 1) {
                Text("Gigante 25×25")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                Text("\(game.difficulty.title) · \(game.filledCount)/625")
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
                    .frame(width: 38, height: 38)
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
            .padding(.vertical, 4)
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
                .padding(.vertical, 4)
                .background(Capsule().fill(Theme.card).overlay(Capsule().stroke(Theme.cardBorder, lineWidth: 1)))
            }
        }
        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
    }

    private var boardContainer: some View {
        GeometryReader { geo in
            let side = max(1, min(geo.size.width, geo.size.height))
            ZStack {
                if game.cells.count == GiantGeometry.cellCount {
                    GiantBoardCanvas(
                        cells: game.cells,
                        selectedIndex: game.selectedIndex,
                        activeDigit: game.activeDigit,
                        wrongCheck: { game.isWrong($0) },
                        scale: scale,
                        offset: offset
                    )
                    .frame(width: side, height: side)
                    .background(Theme.boardBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Theme.gridThick, lineWidth: 1.5)
                    )
                    .contentShape(Rectangle())
                    .gesture(
                        SpatialTapGesture().onEnded { value in
                            if let idx = hitTest(point: value.location, side: side) {
                                game.selectCell(idx)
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
                        Text("Preparando 25×25…")
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                        Text("Generación procedural con solución única")
                            .font(.system(size: 12.5, design: .rounded))
                            .foregroundColor(.secondary)
                    }
                    .frame(width: side, height: side)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Theme.boardBackground)
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: .infinity)
    }

    private func hitTest(point: CGPoint, side: CGFloat) -> Int? {
        let bx = (point.x - side * 0.5 - offset.width) / scale + side * 0.5
        let by = (point.y - side * 0.5 - offset.height) / scale + side * 0.5
        guard bx >= 0, bx < side, by >= 0, by < side else { return nil }
        let cellSize = side / 25.0
        let col = min(24, max(0, Int(bx / cellSize)))
        let row = min(24, max(0, Int(by / cellSize)))
        return row * 25 + col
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
            // Control de zoom compacto
            HStack(spacing: 4) {
                Button { setZoom(scale - 0.6) } label: {
                    Image(systemName: "minus.magnifyingglass")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 28, height: 30)
                }
                .disabled(scale <= minScale + 0.01)

                Button { resetZoom(animated: true) } label: {
                    Text("\(Int(round(scale * 100)))%")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .frame(minWidth: 38, minHeight: 30)
                }

                Button { setZoom(scale + 0.6) } label: {
                    Image(systemName: "plus.magnifyingglass")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(width: 28, height: 30)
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
            .frame(height: 32)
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

    private var giantPauseOverlay: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "pause.circle.fill")
                    .font(.system(size: 68))
                    .foregroundColor(Theme.accent)
                Text("25×25 en pausa")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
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

    private var giantResultOverlay: some View {
        let won = game.state == .won
        return ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: won ? "trophy.fill" : "xmark.octagon.fill")
                    .font(.system(size: 56))
                    .foregroundColor(won ? Color(hex: 0xFFB020) : Theme.danger)
                Text(won ? "¡25×25 completado!" : "Demasiados fallos")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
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
                SecondaryButton(title: "Menú 25×25", systemName: "house.fill") {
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

// MARK: - Canvas vectorial 25×25 (60/120 FPS)

private struct GiantBoardCanvas: View {
    @Environment(\.colorScheme) private var colorScheme

    let cells: [GiantCell]
    let selectedIndex: Int?
    let activeDigit: Int?
    let wrongCheck: (Int) -> Bool
    let scale: CGFloat
    let offset: CGSize

    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            let cellSize = side / 25.0

            context.translateBy(x: side * 0.5 + offset.width, y: side * 0.5 + offset.height)
            context.scaleBy(x: scale, y: scale)
            context.translateBy(x: -side * 0.5, y: -side * 0.5)

            let creamBox = colorScheme == .dark ? Color(hex: 0x262318) : Color(hex: 0xFFF7BE)
            let whiteBox = colorScheme == .dark ? Color(hex: 0x161A24) : Color.white
            let relatedTint = Theme.accent.opacity(colorScheme == .dark ? 0.16 : 0.10)
            let sameTint = Theme.accent.opacity(colorScheme == .dark ? 0.34 : 0.22)
            let selectedTint = Theme.accent.opacity(colorScheme == .dark ? 0.48 : 0.30)
            let wrongTint = Theme.danger.opacity(colorScheme == .dark ? 0.28 : 0.18)

            let selRow = selectedIndex.map { GiantGeometry.row($0) }
            let selCol = selectedIndex.map { GiantGeometry.col($0) }
            let selBox = selectedIndex.map { GiantGeometry.box($0) }

            // 1) Fondos de bloques 5×5 alternos (estilo tablero gigante clásico)
            for br in 0..<5 {
                for bc in 0..<5 {
                    let rect = CGRect(
                        x: CGFloat(bc * 5) * cellSize,
                        y: CGFloat(br * 5) * cellSize,
                        width: cellSize * 5,
                        height: cellSize * 5
                    )
                    context.fill(Path(rect), with: .color((br + bc) % 2 == 0 ? creamBox : whiteBox))
                }
            }

            // 2) Resaltados de selección, fila/columna/bloque, mismo número y error
            for i in 0..<GiantGeometry.cellCount {
                let r = i / 25
                let c = i % 25
                let b = GiantGeometry.box(i)
                let rect = CGRect(x: CGFloat(c) * cellSize, y: CGFloat(r) * cellSize, width: cellSize, height: cellSize)

                if selectedIndex == i {
                    context.fill(Path(rect), with: .color(selectedTint))
                } else if wrongCheck(i) {
                    context.fill(Path(rect), with: .color(wrongTint))
                } else if let active = activeDigit, cells[i].value == active {
                    context.fill(Path(rect), with: .color(sameTint))
                } else if let sr = selRow, let sc = selCol, let sb = selBox, (r == sr || c == sc || b == sb) {
                    context.fill(Path(rect), with: .color(relatedTint))
                }
            }

            // 3) Rejilla fina (1×1) y gruesa (5×5)
            let thinWidth = max(0.35, 0.55 / scale)
            let thickWidth = max(1.1, 1.8 / scale)
            var thinPath = Path()
            var thickPath = Path()
            for i in 0...25 {
                let pos = CGFloat(i) * cellSize
                let target = (i % 5 == 0) ? 1 : 0
                if target == 1 {
                    thickPath.move(to: CGPoint(x: pos, y: 0))
                    thickPath.addLine(to: CGPoint(x: pos, y: side))
                    thickPath.move(to: CGPoint(x: 0, y: pos))
                    thickPath.addLine(to: CGPoint(x: side, y: pos))
                } else {
                    thinPath.move(to: CGPoint(x: pos, y: 0))
                    thinPath.addLine(to: CGPoint(x: pos, y: side))
                    thinPath.move(to: CGPoint(x: 0, y: pos))
                    thinPath.addLine(to: CGPoint(x: side, y: pos))
                }
            }
            context.stroke(thinPath, with: .color(Theme.gridThin), lineWidth: thinWidth)
            context.stroke(thickPath, with: .color(Theme.gridThick), lineWidth: thickWidth)

            // 4) Números (y mini-contador de notas si el zoom lo permite)
            let fontSize = cellSize * 0.50
            let showNoteDots = cellSize * scale >= 24

            for i in 0..<GiantGeometry.cellCount {
                let cell = cells[i]
                let r = i / 25
                let c = i % 25
                let center = CGPoint(x: (CGFloat(c) + 0.5) * cellSize, y: (CGFloat(r) + 0.5) * cellSize)

                if cell.value != 0 {
                    let color: Color
                    if wrongCheck(i) {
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
                } else if showNoteDots && cell.notes != 0 {
                    let noteCount = cell.notes.nonzeroBitCount
                    let txt = Text("•\(noteCount)")
                        .font(.system(size: cellSize * 0.30, weight: .medium, design: .rounded))
                        .foregroundColor(.secondary)
                    context.draw(context.resolve(txt), at: center, anchor: .center)
                }
            }
        }
    }
}

// MARK: - Teclado compacto 5×5 (1...25)

private struct GiantNumberPadView: View {
    @EnvironmentObject private var game: GiantGameViewModel

    var body: some View {
        VStack(spacing: 4) {
            ForEach(0..<5, id: \.self) { row in
                HStack(spacing: 4) {
                    ForEach(0..<5, id: \.self) { col in
                        let digit = row * 5 + col + 1
                        let remaining = game.remainingCount(of: digit)
                        let isSelected = game.activeDigit == digit
                        let isComplete = remaining == 0

                        Button {
                            game.inputDigit(digit)
                        } label: {
                            ZStack {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(isSelected ? Theme.accent : (isComplete ? Theme.card.opacity(0.4) : Theme.card))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                                            .stroke(
                                                game.notesMode ? Theme.accent.opacity(0.55) : (isSelected ? Theme.accent : Theme.cardBorder),
                                                style: game.notesMode
                                                    ? StrokeStyle(lineWidth: 1.2, dash: [3, 2.5])
                                                    : StrokeStyle(lineWidth: 1)
                                            )
                                    )
                                VStack(spacing: 0) {
                                    Text("\(digit)")
                                        .font(.system(size: 15, weight: .bold, design: .rounded))
                                        .foregroundColor(isSelected ? .white : (isComplete ? .secondary.opacity(0.45) : .primary))
                                    Text(remaining > 0 ? "\(remaining)" : " ")
                                        .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundColor(isSelected ? .white.opacity(0.85) : .secondary)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 42)
                            .opacity(isComplete ? 0.38 : 1.0)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .disabled(game.state != .playing)
                        .accessibilityLabel("Número \(digit), quedan \(remaining)")
                    }
                }
            }
        }
    }
}
