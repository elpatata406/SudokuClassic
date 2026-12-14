import SwiftUI

struct StatsView: View {
    @ObservedObject private var store = StatsStore.shared
    @ObservedObject private var secretStore = SecretLevelStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReset = false

    private var visibleDifficulties: [Difficulty] {
        secretStore.isUnlocked ? Difficulty.allCases : Difficulty.publicCases
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(visibleDifficulties) { item in
                    Section {
                        let entry = store.stats(for: item)
                        row("Ganadas / jugadas", "\(entry.won) / \(entry.played)")
                        row("Mejor tiempo", entry.bestTime?.clock ?? "—")
                        row("Tiempo medio", entry.averageTime?.clock ?? "—")
                    } header: {
                        HStack(spacing: 8) {
                            Circle().fill(item.tint).frame(width: 10, height: 10)
                            Text(item.title)
                        }
                    }
                }

                Section {
                    Button("Borrar estadísticas", role: .destructive) {
                        confirmReset = true
                    }
                }
            }
            .navigationTitle("Estadísticas")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Cerrar") { dismiss() }
                }
            }
            .confirmationDialog(
                "¿Borrar todas las estadísticas?",
                isPresented: $confirmReset,
                titleVisibility: .visible
            ) {
                Button("Borrar", role: .destructive) { store.reset() }
                Button("Cancelar", role: .cancel) {}
            }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundColor(.secondary)
                .monospacedDigit()
        }
    }
}
