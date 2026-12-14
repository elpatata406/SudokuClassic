import Combine
import Foundation

struct DifficultyStats: Codable, Equatable {
    var played = 0
    var won = 0
    var bestTime: Int?
    var totalWinTime = 0

    var averageTime: Int? {
        won > 0 ? totalWinTime / won : nil
    }
}

/// Estadísticas persistentes (UserDefaults), una por nivel de dificultad.
final class StatsStore: ObservableObject {
    static let shared = StatsStore()

    @Published private(set) var all: [DifficultyStats]

    private static let storageKey = "sudoku.stats.v1"

    private init() {
        let count = Difficulty.allCases.count
        if let data = UserDefaults.standard.data(forKey: StatsStore.storageKey),
           var decoded = try? JSONDecoder().decode([DifficultyStats].self, from: data) {
            if decoded.count < count {
                decoded.append(contentsOf: repeatElement(DifficultyStats(), count: count - decoded.count))
            }
            all = Array(decoded.prefix(count))
        } else {
            all = [DifficultyStats](repeating: DifficultyStats(), count: count)
        }
    }

    func stats(for difficulty: Difficulty) -> DifficultyStats {
        all[difficulty.rawValue]
    }

    /// Registra el final de una partida. Devuelve `true` si es un nuevo récord de tiempo.
    @discardableResult
    func record(difficulty: Difficulty, won: Bool, time: Int) -> Bool {
        var entry = all[difficulty.rawValue]
        entry.played += 1
        var isRecord = false

        if won {
            entry.won += 1
            entry.totalWinTime += time
            if let best = entry.bestTime {
                if time < best {
                    entry.bestTime = time
                    isRecord = true
                }
            } else {
                entry.bestTime = time
            }
        }

        all[difficulty.rawValue] = entry
        save()
        return isRecord
    }

    func reset() {
        all = [DifficultyStats](repeating: DifficultyStats(), count: Difficulty.allCases.count)
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(all) {
            UserDefaults.standard.set(data, forKey: StatsStore.storageKey)
        }
    }
}
