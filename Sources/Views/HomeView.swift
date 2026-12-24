import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var game: GameViewModel
    @ObservedObject private var secretStore = SecretLevelStore.shared

    @AppStorage("setting.difficulty") private var difficultyRaw = Difficulty.medium.rawValue
    @AppStorage("setting.mode") private var modeRaw = GameMode.relaxed.rawValue
    @AppStorage("setting.limitMistakes") private var limitMistakes = true
    @AppStorage("setting.showTimer") private var showTimer = true

    @State private var showStats = false
    @State private var showSecretCodeSheet = false

    private var difficulty: Difficulty {
        let candidate = Difficulty(rawValue: difficultyRaw) ?? .medium
        if candidate.isSecret && !secretStore.isUnlocked {
            return .medium
        }
        return candidate
    }
    private var mode: GameMode { GameMode(rawValue: modeRaw) ?? .relaxed }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                header
                if let saved = game.savedGamePreview {
                    resumeSection(saved: saved)
                }
                modeSection
                difficultySection
                optionsSection
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom) { playButton }
        .sheet(isPresented: $showStats) { StatsView() }
        .sheet(isPresented: $showSecretCodeSheet) {
            SecretCodeSheet {
                difficultyRaw = Difficulty.megaImpossible.rawValue
            }
        }
    }

    // MARK: Cabecera

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            MiniGridEmblem()

            VStack(alignment: .leading, spacing: 3) {
                Text("Sudoku")
                    .font(.system(size: 38, weight: .heavy, design: .rounded))
                Text("Clásico · Infinito · Sin conexión")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(.secondary)
            }
            Spacer()
            Button {
                Haptics.selection()
                showStats = true
            } label: {
                Image(systemName: "chart.bar.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(Theme.accent)
                    .frame(width: 46, height: 46)
                    .background(
                        Circle()
                            .fill(Theme.card)
                            .overlay(Circle().stroke(Theme.cardBorder, lineWidth: 1))
                    )
            }
            .buttonStyle(PressableButtonStyle())
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundColor(.secondary)
            .tracking(0.8)
    }

    // MARK: Partida guardada

    private func resumeSection(saved: SavedGame) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Partida guardada")
            VStack(spacing: 10) {
                HStack(spacing: 14) {
                    Circle()
                        .fill(saved.difficulty.tint)
                        .frame(width: 12, height: 12)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(saved.difficulty.title)
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                        let timeText = saved.mode == .timed ? saved.remainingTime.clock : saved.elapsed.clock
                        Text("\(saved.mode.title) · \(timeText) · \(saved.filledCount)/81")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(.secondary)
                            .monospacedDigit()
                    }

                    Spacer(minLength: 8)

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

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.cardBorder)
                        Capsule()
                            .fill(saved.difficulty.tint)
                            .frame(width: geo.size.width * CGFloat(saved.filledCount) / 81.0)
                    }
                }
                .frame(height: 5)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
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

    // MARK: Modo

    private var modeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Modo de juego")
            HStack(spacing: 12) {
                ForEach(GameMode.allCases) { item in
                    Button {
                        Haptics.selection()
                        modeRaw = item.rawValue
                    } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Image(systemName: item.icon)
                                .font(.system(size: 22, weight: .semibold))
                            Text(item.title)
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                            Text(item == .timed ? "Límite: \(difficulty.timeLimit / 60) min" : "Sin límite de tiempo")
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .opacity(0.75)
                        }
                        .foregroundColor(mode == item ? .white : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(mode == item ? Theme.accent : Theme.card)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                                        .stroke(mode == item ? Color.clear : Theme.cardBorder, lineWidth: 1)
                                )
                        )
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
        }
    }

    // MARK: Dificultad

    private var difficultySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Dificultad")
            VStack(spacing: 8) {
                ForEach(Difficulty.publicCases) { item in
                    DifficultyRow(difficulty: item, isSelected: item == difficulty) {
                        Haptics.selection()
                        difficultyRaw = item.rawValue
                    }
                }

                if secretStore.isUnlocked {
                    DifficultyRow(
                        difficulty: .megaImpossible,
                        isSelected: difficulty == .megaImpossible
                    ) {
                        Haptics.selection()
                        difficultyRaw = Difficulty.megaImpossible.rawValue
                    }
                } else {
                    LockedSecretRow {
                        Haptics.selection()
                        showSecretCodeSheet = true
                    }
                }
            }
            HStack(spacing: 6) {
                Image(systemName: "lightbulb.fill")
                    .foregroundColor(Theme.hintGreen)
                Text("Ayuda de candidatos activa en los 4 primeros niveles")
            }
            .font(.system(size: 12, weight: .medium, design: .rounded))
            .foregroundColor(.secondary)
        }
    }

    // MARK: Opciones

    private var optionsSection: some View {
        let enforced = difficulty.enforcesMistakeLimit
        let activeLives = difficulty.maxMistakes
        let mistakeToggleBinding = Binding<Bool>(
            get: { enforced ? true : limitMistakes },
            set: { newValue in
                if !enforced { limitMistakes = newValue }
            }
        )

        return VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Opciones")
            VStack(spacing: 0) {
                Toggle(isOn: mistakeToggleBinding) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(enforced ? "Vidas obligatorias: \(activeLives)" : "Límite de \(activeLives) fallos")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                        Text(enforced
                             ? (activeLives == 1
                                ? "En \(difficulty.title) solo tienes 1 vida (el primer fallo termina la partida)"
                                : "En \(difficulty.title) tienes exactamente \(activeLives) vidas")
                             : "La partida termina al llegar al tercer error")
                            .font(.system(size: 12, design: .rounded))
                            .foregroundColor(.secondary)
                    }
                }
                .disabled(enforced)

                if mode == .relaxed {
                    Divider().padding(.vertical, 10)
                    Toggle(isOn: $showTimer) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Mostrar cronómetro")
                                .font(.system(size: 16, weight: .semibold, design: .rounded))
                            Text("Ocúltalo para jugar sin ninguna presión")
                                .font(.system(size: 12, design: .rounded))
                                .foregroundColor(.secondary)
                        }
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

    // MARK: Botón jugar

    private var playButton: some View {
        Button {
            Haptics.impact(.medium)
            game.startGame(
                difficulty: difficulty,
                mode: mode,
                limitMistakes: limitMistakes,
                showTimer: showTimer
            )
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "play.fill")
                Text("Jugar · \(difficulty.title)")
            }
            .font(.system(size: 19, weight: .bold, design: .rounded))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 58)
            .background(Capsule().fill(Theme.accent))
            .shadow(color: Theme.accent.opacity(0.35), radius: 12, y: 6)
        }
        .buttonStyle(PressableButtonStyle())
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 80) // espacio libre para la barra inferior Liquid Glass
    }
}

// MARK: - Componentes

private struct DifficultyRow: View {
    let difficulty: Difficulty
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                LevelBars(level: difficulty.level, tint: difficulty.tint)

                VStack(alignment: .leading, spacing: 2) {
                    Text(difficulty.title)
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(.primary)
                    Text(difficulty.subtitle)
                        .font(.system(size: 13, design: .rounded))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Image(systemName: difficulty.showsCandidateHints ? "lightbulb.fill" : "lightbulb.slash")
                    .font(.system(size: 14))
                    .foregroundColor(difficulty.showsCandidateHints ? Theme.hintGreen : Color.secondary.opacity(0.6))

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundColor(isSelected ? difficulty.tint : Color.secondary.opacity(0.4))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(isSelected ? difficulty.tint : Theme.cardBorder, lineWidth: isSelected ? 2 : 1)
            )
        }
        .buttonStyle(PressableButtonStyle())
    }
}

private struct MiniGridEmblem: View {
    var body: some View {
        VStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { row in
                HStack(spacing: 2) {
                    ForEach(0..<3, id: \.self) { col in
                        let isAccent = (row == 1 && col == 2)
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(isAccent ? Theme.accent : Theme.card)
                            .overlay(
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .stroke(isAccent ? Color.clear : Theme.cardBorder, lineWidth: 0.8)
                            )
                            .frame(width: 12, height: 12)
                    }
                }
            }
        }
        .padding(5)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Theme.subgridTint)
                .overlay(
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(Theme.cardBorder, lineWidth: 1)
                )
        )
    }
}

private struct LevelBars: View {
    let level: Int      // 1...8
    let tint: Color

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(1...Difficulty.allCases.count, id: \.self) { i in
                Capsule()
                    .fill(i <= level ? tint : Color.secondary.opacity(0.22))
                    .frame(width: 3.5, height: CGFloat(5 + i * 3))
            }
        }
        .frame(width: 44, height: 30, alignment: .bottom)
    }
}

private struct LockedSecretRow: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.secondary.opacity(0.12))
                    Image(systemName: "lock.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.secondary)
                }
                .frame(width: 44, height: 30)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Nivel Secreto")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundColor(.primary)
                    Text("Introduce el código de 4 dígitos para desbloquear")
                        .font(.system(size: 13, design: .rounded))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.secondary.opacity(0.25), style: StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
            )
        }
        .buttonStyle(PressableButtonStyle())
    }
}

private struct SecretCodeSheet: View {
    @Environment(\.dismiss) private var dismiss
    let onUnlocked: () -> Void

    @State private var code = ""
    @State private var wrongCode = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                Spacer(minLength: 8)

                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 46))
                    .foregroundColor(Difficulty.impossible.tint)

                VStack(spacing: 6) {
                    Text("Nivel Secreto")
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                    Text("Introduce la contraseña de 4 dígitos.\nSe consigue al completar el nivel Imposible.")
                        .font(.system(size: 14, design: .rounded))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }

                HStack(spacing: 14) {
                    ForEach(0..<4, id: \.self) { idx in
                        let char = idx < code.count ? String(code[code.index(code.startIndex, offsetBy: idx)]) : ""
                        Text(char)
                            .font(.system(size: 28, weight: .bold, design: .monospaced))
                            .frame(width: 54, height: 62)
                            .background(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Theme.card)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(wrongCode ? Theme.danger : (idx == code.count ? Theme.accent : Color.secondary.opacity(0.25)), lineWidth: 2)
                            )
                    }
                }
                .padding(.top, 4)

                Text(wrongCode ? "Código incorrecto. Inténtalo de nuevo." : " ")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(Theme.danger)

                pinKeypad

                Spacer()
            }
            .padding(.horizontal, 24)
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Desbloquear nivel")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
    }

    private var pinKeypad: some View {
        let rows: [[String]] = [
            ["1", "2", "3"],
            ["4", "5", "6"],
            ["7", "8", "9"],
            ["", "0", "⌫"]
        ]

        return VStack(spacing: 10) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 12) {
                    ForEach(row, id: \.self) { key in
                        if key.isEmpty {
                            Color.clear
                                .frame(maxWidth: .infinity)
                                .frame(height: 54)
                        } else {
                            Button {
                                handleKey(key)
                            } label: {
                                Text(key)
                                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                                    .foregroundColor(.primary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 54)
                                    .background(
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .fill(Theme.card)
                                    )
                            }
                            .buttonStyle(PressableButtonStyle())
                        }
                    }
                }
            }
        }
        .frame(maxWidth: 300)
    }

    private func handleKey(_ key: String) {
        if key == "⌫" {
            if !code.isEmpty {
                code.removeLast()
                wrongCode = false
                Haptics.impact(.light)
            }
            return
        }

        guard code.count < 4 else { return }
        wrongCode = false
        code.append(key)
        Haptics.selection()

        if code.count == 4 {
            if SecretLevelStore.shared.unlock(with: code) {
                Haptics.notify(.success)
                onUnlocked()
                dismiss()
            } else {
                Haptics.notify(.error)
                wrongCode = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
                    code = ""
                }
            }
        }
    }
}
