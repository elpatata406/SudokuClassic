import SwiftUI

enum MultiGameState: Equatable {
    case idle
    case loading
    case playing
    case paused
    case won
    case lost
}

struct SavedMultiGame: Codable, Equatable {
    let variant: MultiVariant
    let difficulty: MultiDifficulty
    let cells: [MultiCell]
    let initialCells: [MultiCell]
    let solution: [Int]
    let mistakes: Int
    let elapsed: Int
    let notesMode: Bool
    let limitMistakes: Bool
    let showTimer: Bool
    let updatedAt: Date

    init(
        variant: MultiVariant,
        difficulty: MultiDifficulty,
        cells: [MultiCell],
        initialCells: [MultiCell],
        solution: [Int],
        mistakes: Int,
        elapsed: Int,
        notesMode: Bool,
        limitMistakes: Bool,
        showTimer: Bool,
        updatedAt: Date
    ) {
        self.variant = variant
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
        variant = try container.decode(MultiVariant.self, forKey: .variant)
        difficulty = try container.decode(MultiDifficulty.self, forKey: .difficulty)
        cells = try container.decode([MultiCell].self, forKey: .cells)
        initialCells = try container.decode([MultiCell].self, forKey: .initialCells)
        solution = try container.decode([Int].self, forKey: .solution)
        mistakes = try container.decode(Int.self, forKey: .mistakes)
        elapsed = try container.decode(Int.self, forKey: .elapsed)
        notesMode = try container.decode(Bool.self, forKey: .notesMode)
        limitMistakes = try container.decodeIfPresent(Bool.self, forKey: .limitMistakes) ?? true
        showTimer = try container.decodeIfPresent(Bool.self, forKey: .showTimer) ?? true
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
    }

    var isValid: Bool {
        let count = MultiSudokuLayout.layout(for: variant).uniqueCellCount
        return cells.count == count && initialCells.count == count && solution.count == count
    }

    var filledCount: Int {
        cells.reduce(0) { $0 + ($1.value != 0 ? 1 : 0) }
    }
}

final class MultiGameViewModel: ObservableObject {
    private static let storageKey = "sudoku.multi.savedGame.v1"

    @Published private(set) var variant: MultiVariant = .superSamurai13
    @Published private(set) var difficulty: MultiDifficulty = .medium
    @Published private(set) var limitMistakes = true
    @Published private(set) var showTimer = true
    @Published private(set) var isInGame = false
    @Published private(set) var state: MultiGameState = .idle
    @Published private(set) var cells: [MultiCell] = []
    @Published private(set) var selectedCellID: Int?
    @Published private(set) var activeDigit: Int?
    @Published private(set) var notesMode = false
    @Published private(set) var mistakes = 0
    @Published private(set) var elapsed = 0
    @Published private(set) var savedPreview: SavedMultiGame?
    @Published private var history: [[MultiCell]] = []

    private var solution: [Int] = []
    private var initialCells: [MultiCell] = []
    private var timer: Timer?
    private var loadTask: Task<Void, Never>?

    init() {
        savedPreview = Self.loadSaved()
    }

    var layout: MultiSudokuLayout {
        MultiSudokuLayout.layout(for: variant)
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
        guard state == .playing, let id = selectedCellID, cells.indices.contains(id) else { return false }
        let c = cells[id]
        return !c.isGiven && (c.value != 0 || c.notes != 0)
    }

    var filledCount: Int {
        cells.reduce(0) { $0 + ($1.value != 0 ? 1 : 0) }
    }

    var progressRatio: Double {
        guard !cells.isEmpty else { return 0 }
        return Double(filledCount) / Double(cells.count)
    }

    var isFinished: Bool {
        state == .won || state == .lost
    }

    func prewarm(variant: MultiVariant, difficulty: MultiDifficulty) {
        Task {
            await MultiPuzzleCache.shared.prewarm(variant: variant, difficulty: difficulty)
        }
    }

    func startGame(
        variant: MultiVariant,
        difficulty: MultiDifficulty,
        limitMistakes: Bool = true,
        showTimer: Bool = true
    ) {
        self.variant = variant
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

        variant = saved.variant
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
        selectedCellID = nil
        activeDigit = nil
        isInGame = true
        state = .playing
        startTimer()
        prewarm(variant: variant, difficulty: difficulty)
    }

    func newGame() {
        beginLoad()
    }

    func restartPuzzle() {
        guard initialCells.count == layout.uniqueCellCount else { return }
        cells = initialCells
        history = []
        mistakes = 0
        elapsed = 0
        notesMode = false
        selectedCellID = nil
        activeDigit = nil
        state = .playing
        startTimer()
        persist()
    }

    func exitToMenu() {
        let shouldSave = (state == .playing || state == .paused) && cells.count == layout.uniqueCellCount
        stopTimer()
        loadTask?.cancel()
        loadTask = nil
        if shouldSave { persist() }
        state = .idle
        selectedCellID = nil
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

    func selectCell(_ cellID: Int) {
        guard state == .playing, cells.indices.contains(cellID) else { return }
        Haptics.selection()
        if selectedCellID == cellID {
            selectedCellID = nil
            activeDigit = nil
            return
        }
        selectedCellID = cellID
        let val = cells[cellID].value
        activeDigit = val != 0 ? val : nil
    }

    func inputDigit(_ digit: Int) {
        guard state == .playing, (1...9).contains(digit) else { return }

        if let id = selectedCellID, cells.indices.contains(id) {
            if notesMode {
                if !cells[id].isGiven && cells[id].value == 0 {
                    activeDigit = digit
                    toggleNote(digit, at: id)
                    return
                }
            } else if !cells[id].isGiven && (cells[id].value == 0 || cells[id].value != solution[id]) {
                activeDigit = digit
                placeDigit(digit, at: id)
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
        guard canEraseSelection, let id = selectedCellID else { return }
        pushHistory()
        cells[id].value = 0
        cells[id].notes = 0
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

    func isWrong(_ cellID: Int) -> Bool {
        guard cells.indices.contains(cellID), solution.indices.contains(cellID) else { return false }
        let v = cells[cellID].value
        return v != 0 && v != solution[cellID]
    }

    /// Cuántas casillas únicas faltan por rellenar correctamente con `digit`.
    func remainingCount(of digit: Int) -> Int {
        guard !solution.isEmpty, cells.count == solution.count else { return 0 }
        var remaining = 0
        for i in 0..<solution.count where solution[i] == digit && cells[i].value != digit {
            remaining += 1
        }
        return remaining
    }

    // MARK: Internos

    private func beginLoad() {
        stopTimer()
        loadTask?.cancel()
        cells = []
        history = []
        selectedCellID = nil
        activeDigit = nil
        notesMode = false
        mistakes = 0
        elapsed = 0
        state = .loading

        let targetVariant = variant
        let targetDifficulty = difficulty
        loadTask = Task { [weak self] in
            let puzzle = await MultiPuzzleCache.shared.nextPuzzle(
                variant: targetVariant,
                difficulty: targetDifficulty
            )
            if Task.isCancelled { return }
            await MainActor.run {
                self?.apply(puzzle)
            }
        }
    }

    @MainActor
    private func apply(_ puzzle: MultiPuzzle) {
        solution = puzzle.solution
        cells = puzzle.puzzle.map { MultiCell(value: $0, notes: 0, isGiven: $0 != 0) }
        initialCells = cells
        history = []
        mistakes = 0
        elapsed = 0
        notesMode = false
        selectedCellID = nil
        activeDigit = nil
        state = .playing
        startTimer()
        persist()
    }

    private func placeDigit(_ digit: Int, at cellID: Int) {
        if cells[cellID].value == digit { return }
        pushHistory()
        cells[cellID].value = digit
        cells[cellID].notes = 0

        let bit = 1 << digit
        for peer in layout.peers[cellID] {
            cells[peer].notes &= ~bit
        }

        if digit != solution[cellID] {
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
        for i in 0..<cells.count where cells[i].value != solution[i] {
            allSolved = false
            break
        }
        if allSolved {
            finish(won: true)
        } else {
            persist()
        }
    }

    private func toggleNote(_ digit: Int, at cellID: Int) {
        pushHistory()
        cells[cellID].notes ^= (1 << digit)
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
        selectedCellID = nil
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
        let count = layout.uniqueCellCount
        guard cells.count == count,
              initialCells.count == count,
              solution.count == count,
              state == .playing || state == .paused else { return }

        let saved = SavedMultiGame(
            variant: variant,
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

    private static func loadSaved() -> SavedMultiGame? {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode(SavedMultiGame.self, from: data),
              decoded.isValid else {
            return nil
        }
        return decoded
    }

    deinit {
        timer?.invalidate()
    }
}
