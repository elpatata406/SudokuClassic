import SwiftUI

enum GiantGameState: Equatable {
    case idle
    case loading
    case playing
    case paused
    case won
    case lost
}

struct SavedGiantGame: Codable, Equatable {
    let difficulty: GiantDifficulty
    let cells: [GiantCell]
    let initialCells: [GiantCell]
    let solution: [Int]
    let mistakes: Int
    let elapsed: Int
    let notesMode: Bool
    let limitMistakes: Bool
    let showTimer: Bool
    let updatedAt: Date

    init(
        difficulty: GiantDifficulty,
        cells: [GiantCell],
        initialCells: [GiantCell],
        solution: [Int],
        mistakes: Int,
        elapsed: Int,
        notesMode: Bool,
        limitMistakes: Bool,
        showTimer: Bool,
        updatedAt: Date
    ) {
        self.difficulty = difficulty
        self.cells = cells
        self.initialCells = initialCells
        self.solution = solution
        self.mistakes = mistakes
        self.elapsed = elapsed
        self.notesMode = notesMode
        self.limitMistakes = limitMistakes
        self.showTimer = showTimer
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        difficulty = try container.decode(GiantDifficulty.self, forKey: .difficulty)
        cells = try container.decode([GiantCell].self, forKey: .cells)
        initialCells = try container.decode([GiantCell].self, forKey: .initialCells)
        solution = try container.decode([Int].self, forKey: .solution)
        mistakes = try container.decode(Int.self, forKey: .mistakes)
        elapsed = try container.decode(Int.self, forKey: .elapsed)
        notesMode = try container.decode(Bool.self, forKey: .notesMode)
        limitMistakes = try container.decodeIfPresent(Bool.self, forKey: .limitMistakes) ?? true
        showTimer = try container.decodeIfPresent(Bool.self, forKey: .showTimer) ?? true
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }

    var isValid: Bool {
        cells.count == GiantGeometry.cellCount
            && initialCells.count == GiantGeometry.cellCount
            && solution.count == GiantGeometry.cellCount
    }

    var filledCount: Int {
        cells.reduce(0) { $0 + ($1.value != 0 ? 1 : 0) }
    }
}

final class GiantGameViewModel: ObservableObject {
    private static let storageKey = "sudoku.giant.savedGame.v1"

    @Published private(set) var difficulty: GiantDifficulty = .easy
    @Published private(set) var limitMistakes = true
    @Published private(set) var showTimer = true
    @Published private(set) var isInGame = false
    @Published private(set) var state: GiantGameState = .idle
    @Published private(set) var cells: [GiantCell] = []
    @Published private(set) var selectedIndex: Int?
    @Published private(set) var activeDigit: Int?
    @Published private(set) var notesMode = false
    @Published private(set) var mistakes = 0
    @Published private(set) var elapsed = 0
    @Published private(set) var savedPreview: SavedGiantGame?
    @Published private var history: [[GiantCell]] = []

    private var solution: [Int] = []
    private var initialCells: [GiantCell] = []
    private var timer: Timer?
    private var loadTask: Task<Void, Never>?

    init() {
        savedPreview = Self.loadSaved()
    }

    var maxMistakes: Int {
        difficulty.maxMistakes
    }

    var mistakesText: String {
        limitMistakes ? "\(mistakes)/\(maxMistakes)" : "\(mistakes)"
    }

    var canUndo: Bool {
        state == .playing && !history.isEmpty
    }

    var canEraseSelection: Bool {
        guard state == .playing, let idx = selectedIndex, cells.indices.contains(idx) else { return false }
        let c = cells[idx]
        return !c.isGiven && (c.value != 0 || c.notes != 0)
    }

    var filledCount: Int {
        cells.reduce(0) { $0 + ($1.value != 0 ? 1 : 0) }
    }

    var progressRatio: Double {
        guard !cells.isEmpty else { return 0 }
        return Double(filledCount) / Double(GiantGeometry.cellCount)
    }

    var isFinished: Bool {
        state == .won || state == .lost
    }

    func prewarm(difficulty: GiantDifficulty) {
        Task {
            await GiantPuzzleCache.shared.prewarm(difficulty: difficulty)
        }
    }

    func startGame(difficulty: GiantDifficulty, limitMistakes: Bool = true, showTimer: Bool = true) {
        self.difficulty = difficulty
        self.limitMistakes = limitMistakes
        self.showTimer = showTimer
        isInGame = true
        beginLoad()
    }

    func resumeSavedGame() {
        guard let saved = Self.loadSaved() ?? savedPreview, saved.isValid else { return }
        stopTimer()
        loadTask?.cancel()
        loadTask = nil

        difficulty = saved.difficulty
        limitMistakes = saved.limitMistakes
        showTimer = saved.showTimer
        cells = saved.cells
        initialCells = saved.initialCells
        solution = saved.solution
        history = []
        mistakes = saved.mistakes
        elapsed = saved.elapsed
        notesMode = saved.notesMode
        selectedIndex = nil
        activeDigit = nil
        isInGame = true
        state = .playing
        startTimer()
        prewarm(difficulty: difficulty)
    }

    func newGame() {
        beginLoad()
    }

    func restartPuzzle() {
        guard initialCells.count == GiantGeometry.cellCount else { return }
        cells = initialCells
        history = []
        mistakes = 0
        elapsed = 0
        notesMode = false
        selectedIndex = nil
        activeDigit = nil
        state = .playing
        startTimer()
        persist()
    }

    func exitToMenu() {
        let shouldSave = (state == .playing || state == .paused) && cells.count == GiantGeometry.cellCount
        stopTimer()
        loadTask?.cancel()
        loadTask = nil
        if shouldSave { persist() }
        state = .idle
        selectedIndex = nil
        activeDigit = nil
        isInGame = false
    }

    func pause() {
        guard state == .playing else { return }
        state = .paused
        stopTimer()
        persist()
    }

    func resume() {
        guard state == .paused else { return }
        state = .playing
        startTimer()
    }

    func handleSceneInactive() {
        if state == .playing {
            pause()
        } else if state == .paused {
            persist()
        }
    }

    // MARK: Interacción

    func selectCell(_ index: Int) {
        guard state == .playing, cells.indices.contains(index) else { return }
        Haptics.selection()
        if selectedIndex == index {
            selectedIndex = nil
            activeDigit = nil
            return
        }
        selectedIndex = index
        let val = cells[index].value
        activeDigit = val != 0 ? val : nil
    }

    func inputDigit(_ digit: Int) {
        guard state == .playing, (1...25).contains(digit) else { return }

        if let index = selectedIndex, cells.indices.contains(index) {
            if notesMode {
                if !cells[index].isGiven && cells[index].value == 0 {
                    activeDigit = digit
                    toggleNote(digit, at: index)
                    return
                }
            } else if !cells[index].isGiven && (cells[index].value == 0 || cells[index].value != solution[index]) {
                activeDigit = digit
                placeDigit(digit, at: index)
                return
            }
        }

        Haptics.impact(.light)
        activeDigit = (activeDigit == digit) ? nil : digit
    }

    func toggleNotesMode() {
        guard state == .playing else { return }
        notesMode.toggle()
        Haptics.impact(.light)
    }

    func eraseSelection() {
        guard canEraseSelection, let idx = selectedIndex else { return }
        pushHistory()
        cells[idx].value = 0
        cells[idx].notes = 0
        activeDigit = nil
        Haptics.impact(.light)
        persist()
    }

    func undo() {
        guard state == .playing, let prev = history.popLast() else { return }
        cells = prev
        Haptics.impact(.light)
        persist()
    }

    func isWrong(_ index: Int) -> Bool {
        guard cells.indices.contains(index), solution.indices.contains(index) else { return false }
        let v = cells[index].value
        return v != 0 && v != solution[index]
    }

    func remainingCount(of digit: Int) -> Int {
        guard solution.count == GiantGeometry.cellCount, cells.count == GiantGeometry.cellCount else { return 25 }
        var placed = 0
        for i in 0..<GiantGeometry.cellCount where cells[i].value == digit && solution[i] == digit {
            placed += 1
        }
        return max(0, 25 - placed)
    }

    // MARK: Internos

    private func beginLoad() {
        stopTimer()
        loadTask?.cancel()
        cells = []
        history = []
        selectedIndex = nil
        activeDigit = nil
        notesMode = false
        mistakes = 0
        elapsed = 0
        state = .loading

        let targetDifficulty = difficulty
        loadTask = Task { [weak self] in
            let puzzle = await GiantPuzzleCache.shared.nextPuzzle(for: targetDifficulty)
            if Task.isCancelled { return }
            await MainActor.run {
                self?.apply(puzzle)
            }
        }
    }

    @MainActor
    private func apply(_ puzzle: GiantPuzzle) {
        solution = puzzle.solution
        cells = puzzle.puzzle.map { GiantCell(value: $0, notes: 0, isGiven: $0 != 0) }
        initialCells = cells
        history = []
        mistakes = 0
        elapsed = 0
        notesMode = false
        selectedIndex = nil
        activeDigit = nil
        state = .playing
        startTimer()
        persist()
    }

    private func placeDigit(_ digit: Int, at index: Int) {
        if cells[index].value == digit { return }
        pushHistory()
        cells[index].value = digit
        cells[index].notes = 0

        let bit = UInt32(1) << digit
        for peer in GiantGeometry.peers[index] {
            cells[peer].notes &= ~bit
        }

        if digit != solution[index] {
            mistakes += 1
            Haptics.notify(.error)
            if limitMistakes && mistakes >= maxMistakes {
                finish(won: false)
            } else {
                persist()
            }
            return
        }

        Haptics.impact(.medium)
        var allSolved = true
        for i in 0..<GiantGeometry.cellCount where cells[i].value != solution[i] {
            allSolved = false
            break
        }
        if allSolved {
            finish(won: true)
        } else {
            persist()
        }
    }

    private func toggleNote(_ digit: Int, at index: Int) {
        pushHistory()
        cells[index].notes ^= (UInt32(1) << digit)
        Haptics.impact(.light)
        persist()
    }

    private func pushHistory() {
        history.append(cells)
        if history.count > 40 {
            history.removeFirst()
        }
    }

    private func finish(won: Bool) {
        stopTimer()
        clearSaved()
        state = won ? .won : .lost
        selectedIndex = nil
        activeDigit = nil
        Haptics.notify(won ? .success : .error)
    }

    private func startTimer() {
        stopTimer()
        let newTimer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self, self.state == .playing else { return }
            self.elapsed += 1
            if self.elapsed % 5 == 0 {
                self.persist()
            }
        }
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func persist() {
        guard cells.count == GiantGeometry.cellCount,
              initialCells.count == GiantGeometry.cellCount,
              solution.count == GiantGeometry.cellCount,
              state == .playing || state == .paused else { return }

        let saved = SavedGiantGame(
            difficulty: difficulty,
            cells: cells,
            initialCells: initialCells,
            solution: solution,
            mistakes: mistakes,
            elapsed: elapsed,
            notesMode: notesMode,
            limitMistakes: limitMistakes,
            showTimer: showTimer,
            updatedAt: Date()
        )
        savedPreview = saved
        if let data = try? JSONEncoder().encode(saved) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    private func clearSaved() {
        savedPreview = nil
        UserDefaults.standard.removeObject(forKey: Self.storageKey)
    }

    private static func loadSaved() -> SavedGiantGame? {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(SavedGiantGame.self, from: data),
              decoded.isValid else {
            return nil
        }
        return decoded
    }

    deinit {
        timer?.invalidate()
    }
}
