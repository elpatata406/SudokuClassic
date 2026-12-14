import Combine
import Foundation

/// Estado persistente de una partida en curso.
struct SavedGame: Codable, Equatable {
    let difficultyRaw: Int
    let modeRaw: Int
    let limitMistakes: Bool
    let showTimer: Bool
    let cells: [SudokuCell]
    let initialCells: [SudokuCell]
    let solution: [Int]
    let history: [[SudokuCell]]
    let mistakes: Int
    let elapsed: Int
    let notesMode: Bool
    let selectedIndex: Int?
    let activeDigit: Int?
    let shouldAutoResumeOnLaunch: Bool
    let updatedAt: Date

    var difficulty: Difficulty {
        Difficulty(rawValue: difficultyRaw) ?? .medium
    }

    var mode: GameMode {
        GameMode(rawValue: modeRaw) ?? .relaxed
    }

    var remainingTime: Int {
        max(0, difficulty.timeLimit - elapsed)
    }

    var filledCount: Int {
        cells.reduce(0) { $0 + ($1.value != 0 ? 1 : 0) }
    }

    var isValid: Bool {
        cells.count == 81 && initialCells.count == 81 && solution.count == 81
    }
}

enum GameStorage {
    private static let savedGameKey = "sudoku.savedGame.v1"

    static func save(_ game: SavedGame) {
        if let data = try? JSONEncoder().encode(game) {
            UserDefaults.standard.set(data, forKey: savedGameKey)
        }
    }

    static func load() -> SavedGame? {
        guard let data = UserDefaults.standard.data(forKey: savedGameKey),
              let decoded = try? JSONDecoder().decode(SavedGame.self, from: data),
              decoded.isValid else {
            return nil
        }
        return decoded
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: savedGameKey)
    }
}

/// Estado persistente del nivel secreto desbloqueable con la contraseña 8593.
final class SecretLevelStore: ObservableObject {
    static let shared = SecretLevelStore()
    static let requiredCode = "8593"

    @Published private(set) var isUnlocked: Bool

    private static let unlockedKey = "sudoku.secretLevelUnlocked.v1"

    private init() {
        isUnlocked = UserDefaults.standard.bool(forKey: Self.unlockedKey)
    }

    @discardableResult
    func unlock(with code: String) -> Bool {
        guard code == Self.requiredCode else { return false }
        isUnlocked = true
        UserDefaults.standard.set(true, forKey: Self.unlockedKey)
        return true
    }
}
