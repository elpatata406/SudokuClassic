import SwiftUI

enum LossReason: Equatable {
    case mistakes
    case time
}

enum GameState: Equatable {
    case idle
    case loading
    case playing
    case paused
    case won
    case lost(LossReason)
}

struct GameSummary {
    let time: Int
    let mistakes: Int
    let isNewRecord: Bool
    let bestTime: Int?
}

final class GameViewModel: ObservableObject {
    static let maxMistakes = 3

    // MARK: Configuración de la partida
    @Published private(set) var difficulty: Difficulty = .medium
    @Published private(set) var mode: GameMode = .relaxed
    @Published private(set) var limitMistakes = true
    @Published private(set) var showTimer = true

    // MARK: Estado
    @Published private(set) var isInGame = false
    @Published private(set) var state: GameState = .idle
    @Published private(set) var cells: [SudokuCell] = []
    @Published private(set) var selectedIndex: Int?
    @Published private(set) var activeDigit: Int?
    @Published private(set) var notesMode = false
    @Published private(set) var mistakes = 0
    @Published private(set) var elapsed = 0
    @Published private(set) var summary: GameSummary?
    @Published private var history: [[SudokuCell]] = []

    private var solution: [Int] = []
    private var initialCells: [SudokuCell] = []
    private var timer: Timer?
    private var generationTask: Task<Void, Never>?

    // MARK: - Propiedades derivadas

    var canUndo: Bool {
        state == .playing && !history.isEmpty
    }

    var isFinished: Bool {
        switch state {
        case .won, .lost: return true
        default: return false
        }
    }

    var remainingTime: Int {
        max(0, difficulty.timeLimit - elapsed)
    }

    var mistakesText: String {
        limitMistakes ? "\(mistakes)/\(Self.maxMistakes)" : "\(mistakes)"
    }

    var canEraseSelection: Bool {
        guard state == .playing, let index = selectedIndex, cells.indices.contains(index) else { return false }
        let cell = cells[index]
        return !cell.isGiven && (cell.value != 0 || cell.notes != 0)
    }

    /// Casillas vacías donde el número activo es legal (solo en los 4 primeros niveles).
    var candidateIndices: Set<Int> {
        guard difficulty.showsCandidateHints,
              state == .playing,
              let digit = activeDigit,
              cells.count == 81 else { return [] }

        var result = Set<Int>()
        for i in 0..<81 where cells[i].value == 0 && canPlace(digit, at: i) {
            result.insert(i)
        }
        return result
    }

    // MARK: - Ciclo de vida de la partida

    func startGame(difficulty: Difficulty, mode: GameMode, limitMistakes: Bool, showTimer: Bool) {
        self.difficulty = difficulty
        self.mode = mode
        self.limitMistakes = limitMistakes
        self.showTimer = showTimer
        isInGame = true
        beginGeneration()
    }

    /// Nueva partida con la misma configuración.
    func newGame() {
        beginGeneration()
    }

    /// Reinicia el MISMO tablero desde cero.
    func restartPuzzle() {
        guard !initialCells.isEmpty else { return }
        cells = initialCells
        history = []
        mistakes = 0
        elapsed = 0
        notesMode = false
        selectedIndex = nil
        activeDigit = nil
        summary = nil
        state = .playing
        startTimer()
    }

    func exitToMenu() {
        stopTimer()
        generationTask?.cancel()
        state = .idle
        cells = []
        history = []
        selectedIndex = nil
        activeDigit = nil
        summary = nil
        isInGame = false
    }

    func pause() {
        guard state == .playing else { return }
        state = .paused
        stopTimer()
    }

    func resume() {
        guard state == .paused else { return }
        state = .playing
        startTimer()
    }

    // MARK: - Interacción

    func selectCell(_ index: Int) {
        guard state == .playing, cells.indices.contains(index) else { return }
        Haptics.selection()

        if selectedIndex == index {
            selectedIndex = nil
            activeDigit = nil
            return
        }

        selectedIndex = index
        let value = cells[index].value
        activeDigit = value != 0 ? value : nil
    }

    /// Pulsación de un número del teclado.
    /// - Si hay una casilla editable seleccionada: coloca el número (o la anotación en modo notas).
    /// - Si no: solo resalta ese número en el tablero (y sus candidatos en los niveles con ayuda).
    func inputDigit(_ digit: Int) {
        guard state == .playing, (1...9).contains(digit) else { return }

        if let index = selectedIndex {
            if notesMode {
                if canEditNotes(at: index) {
                    activeDigit = digit
                    toggleNote(digit, at: index)
                    return
                }
            } else if canOverwrite(at: index) {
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
        guard canEraseSelection, let index = selectedIndex else { return }
        pushHistory()
        cells[index].value = 0
        cells[index].notes = 0
        activeDigit = nil
        Haptics.impact(.light)
    }

    func undo() {
        guard state == .playing, let previous = history.popLast() else { return }
        cells = previous
        Haptics.impact(.light)
    }

    // MARK: - Consultas para la interfaz

    func isRelated(_ index: Int) -> Bool {
        guard let selected = selectedIndex, selected != index else { return false }
        return SudokuGeometry.row(index) == SudokuGeometry.row(selected)
            || SudokuGeometry.col(index) == SudokuGeometry.col(selected)
            || SudokuGeometry.box(index) == SudokuGeometry.box(selected)
    }

    func isWrong(_ index: Int) -> Bool {
        guard cells.indices.contains(index), solution.indices.contains(index) else { return false }
        let value = cells[index].value
        return value != 0 && value != solution[index]
    }

    /// Cuántas veces falta por colocar (correctamente) un número.
    func remainingCount(of digit: Int) -> Int {
        guard solution.count == 81, cells.count == 81 else { return 9 }
        var placed = 0
        for i in 0..<81 where cells[i].value == digit && solution[i] == digit {
            placed += 1
        }
        return max(0, 9 - placed)
    }

    // MARK: - Lógica interna

    private func beginGeneration() {
        stopTimer()
        generationTask?.cancel()
        cells = []
        history = []
        selectedIndex = nil
        activeDigit = nil
        summary = nil
        notesMode = false
        state = .loading

        let difficulty = self.difficulty
        generationTask = Task.detached(priority: .userInitiated) { [weak self] in
            let generated = SudokuGenerator.generate(
                difficulty: difficulty,
                isCancelled: { Task.isCancelled }
            )
            if Task.isCancelled { return }
            await self?.apply(generated)
        }
    }

    @MainActor
    private func apply(_ generated: GeneratedPuzzle) {
        solution = generated.solution
        cells = generated.puzzle.map { SudokuCell(value: $0, notes: 0, isGiven: $0 != 0) }
        initialCells = cells
        history = []
        mistakes = 0
        elapsed = 0
        notesMode = false
        selectedIndex = nil
        activeDigit = nil
        summary = nil
        state = .playing
        startTimer()
    }

    private func canOverwrite(at index: Int) -> Bool {
        let cell = cells[index]
        if cell.isGiven { return false }
        return cell.value == 0 || cell.value != solution[index]
    }

    private func canEditNotes(at index: Int) -> Bool {
        let cell = cells[index]
        return !cell.isGiven && cell.value == 0
    }

    private func canPlace(_ digit: Int, at index: Int) -> Bool {
        for peer in SudokuGeometry.peers[index] where cells[peer].value == digit {
            return false
        }
        return true
    }

    private func placeDigit(_ digit: Int, at index: Int) {
        if cells[index].value == digit { return }
        pushHistory()

        cells[index].value = digit
        cells[index].notes = 0

        // Autolimpieza de anotaciones en fila, columna y bloque.
        let bit = 1 << digit
        for peer in SudokuGeometry.peers[index] {
            cells[peer].notes &= ~bit
        }

        if digit != solution[index] {
            mistakes += 1
            Haptics.notify(.error)
            if limitMistakes && mistakes >= Self.maxMistakes {
                finishLost(.mistakes)
            }
            return
        }

        Haptics.impact(.medium)
        checkCompletion()
    }

    private func toggleNote(_ digit: Int, at index: Int) {
        pushHistory()
        cells[index].notes ^= (1 << digit)
        Haptics.impact(.light)
    }

    private func pushHistory() {
        history.append(cells)
        if history.count > 300 {
            history.removeFirst()
        }
    }

    private func checkCompletion() {
        for i in 0..<81 where cells[i].value != solution[i] {
            return
        }
        finishWon()
    }

    private func finishWon() {
        stopTimer()
        state = .won
        selectedIndex = nil
        activeDigit = nil
        let isRecord = StatsStore.shared.record(difficulty: difficulty, won: true, time: elapsed)
        summary = GameSummary(
            time: elapsed,
            mistakes: mistakes,
            isNewRecord: isRecord,
            bestTime: StatsStore.shared.stats(for: difficulty).bestTime
        )
        Haptics.notify(.success)
    }

    private func finishLost(_ reason: LossReason) {
        stopTimer()
        state = .lost(reason)
        selectedIndex = nil
        activeDigit = nil
        StatsStore.shared.record(difficulty: difficulty, won: false, time: elapsed)
        summary = GameSummary(
            time: elapsed,
            mistakes: mistakes,
            isNewRecord: false,
            bestTime: StatsStore.shared.stats(for: difficulty).bestTime
        )
        Haptics.notify(.error)
    }

    // MARK: Temporizador

    private func startTimer() {
        stopTimer()
        let newTimer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(newTimer, forMode: .common)
        timer = newTimer
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func tick() {
        guard state == .playing else { return }
        elapsed += 1
        if mode == .timed && remainingTime == 0 {
            finishLost(.time)
        }
    }

    deinit {
        timer?.invalidate()
    }
}
