import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var game: GameViewModel

    @AppStorage("setting.difficulty") private var difficultyRaw = Difficulty.medium.rawValue
    @AppStorage("setting.mode") private var modeRaw = GameMode.relaxed.rawValue
    @AppStorage("setting.limitMistakes") private var limitMistakes = true
    @AppStorage("setting.showTimer") private var showTimer = true

    @State private var showStats = false

    private var difficulty: Difficulty { Difficulty(rawValue: difficultyRaw) ?? .medium }
    private var mode: GameMode { GameMode(rawValue: modeRaw) ?? .relaxed }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                header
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
    }

    // MARK: Cabecera

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Sudoku")
                    .font(.system(size: 44, weight: .heavy, design: .rounded))
                Text("Clásico · Infinito · Sin conexión")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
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
                    .background(Circle().fill(Theme.card))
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
                ForEach(Difficulty.allCases) { item in
                    DifficultyRow(difficulty: item, isSelected: item == difficulty) {
                        Haptics.selection()
                        difficultyRaw = item.rawValue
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
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Opciones")
            VStack(spacing: 0) {
                Toggle(isOn: $limitMistakes) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Límite de \(GameViewModel.maxMistakes) fallos")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                        Text("La partida termina al llegar al tercer error")
                            .font(.system(size: 12, design: .rounded))
                            .foregroundColor(.secondary)
                    }
                }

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
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.card))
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
        .padding(.vertical, 10)
        .background(.ultraThinMaterial)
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
                    .stroke(isSelected ? difficulty.tint : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(PressableButtonStyle())
    }
}

private struct LevelBars: View {
    let level: Int      // 1...7
    let tint: Color

    var body: some View {
        HStack(alignment: .bottom, spacing: 2) {
            ForEach(1...7, id: \.self) { i in
                Capsule()
                    .fill(i <= level ? tint : Color.secondary.opacity(0.22))
                    .frame(width: 4, height: CGFloat(6 + i * 3))
            }
        }
        .frame(width: 42, height: 30, alignment: .bottom)
    }
}
