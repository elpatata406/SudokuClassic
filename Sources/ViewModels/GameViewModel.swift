import SwiftUI
import UIKit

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
    private static let maxPersistedHistory = 80
    private static let adMessages = [
        "Te quiero mucho sofía",
        "Espero que te gusten estos anuncios",
        "Eres mi mundo entero",
        "Muy bien mivida",
        "Pensaste que era una frase bonita, pero era yo, Dio",
        "GUAU esta frase tenia un 0,001% de salir (en realidad es mentira, me aburro mucho)",
        "Cada dia contigo es más bonito que el anterior, te amo mivida",
        "Ole mi mujer resolviendo sudokus",
        "Recuerda que le tienes que responder a tu marido de vez en cuando miamor"
    ]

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
    @Published private(set) var savedGamePreview: SavedGame?
    @Published private(set) var showingCompletionAd = false
    @Published private(set) var completionAdMessage = ""
    @Published private var history: [[SudokuCell]] = []

    private var solution: [Int] = []
    private var initialCells: [SudokuCell] = []
    private var timer: Timer?
    private var generationTask: Task<Void, Never>?
    private var lifecycleObservers: [NSObjectProtocol] = []

    init() {
        restoreSavedGameIfAvailable()
        observeAppLifecycle()
    }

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

    var maxMistakes: Int {
        difficulty.maxMistakes
    }

    var isMistakeLimitActive: Bool {
        limitMistakes || difficulty.enforcesMistakeLimit
    }

    var mistakesText: String {
        isMistakeLimitActive ? "\(mistakes)/\(maxMistakes)" : "\(mistakes)"
    }

    var canEraseSelection: Bool {
        guard state == .playing, let index = selectedIndex, cells.indices.contains(index) else { return false }
        let cell = cells[index]
        return !cell.isGiven && (cell.value != 0 || cell.notes != 0)
    }

    /// Casillas vacías donde el número activo es legal (solo en los 4 primeros niveles).
    var candidateIndices: Set<Int> {
        candidateIndices(for: activeDigit)
    }

    func candidateIndices(for digit: Int?) -> Set<Int> {
        guard difficulty.showsCandidateHints,
              state == .playing,
              let digit = digit,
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
        showingCompletionAd = false
        isInGame = true
        beginGeneration()
    }

    func resumeSavedGame() {
        guard let saved = GameStorage.load() ?? savedGamePreview, saved.isValid else { return }
        applySavedGame(saved, autoEnterGame: true)
    }

    func discardSavedGame() {
        clearSavedGame()
    }

    /// Nueva partida con la misma configuración.
    func newGame() {
        showingCompletionAd = false
        beginGeneration()
    }

    /// Reinicia el MISMO tablero desde cero.
    func restartPuzzle() {
        guard initialCells.count == 81 else { return }
        cells = initialCells
        history = []
        mistakes = 0
        elapsed = 0
        notesMode = false
        selectedIndex = nil
        activeDigit = nil
        summary = nil
        showingCompletionAd = false
        state = .playing
        startTimer()
        persistCurrentGame(autoResumeOnLaunch: true)
    }

    func exitToMenu() {
        let shouldPersist = (state == .playing || state == .paused) && cells.count == 81
        stopTimer()
        generationTask?.cancel()
        generationTask = nil
        if shouldPersist {
            persistCurrentGame(autoResumeOnLaunch: false)
        }
        state = .idle
        selectedIndex = nil
        activeDigit = nil
        summary = nil
        showingCompletionAd = false
        isInGame = false
    }

    func pause() {
        guard state == .playing else { return }
        state = .paused
        stopTimer()
        persistCurrentGame(autoResumeOnLaunch: isInGame)
    }

    func resume() {
        guard state == .paused else { return }
        state = .playing
        startTimer()
        persistCurrentGame(autoResumeOnLaunch: true)
    }

    func handleSceneInactive() {
        guard isInGame else { return }
        if state == .playing {
            state = .paused
            stopTimer()
        }
        if state == .paused {
            persistCurrentGame(autoResumeOnLaunch: true)
        }
    }

    func dismissCompletionAd() {
        showingCompletionAd = false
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

    /// Suelta un número arrastrado directamente sobre una casilla concreta.
    func dropDigit(_ digit: Int, at index: Int) {
        guard state == .playing, (1...9).contains(digit), cells.indices.contains(index) else { return }
        selectedIndex = index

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

        let current = cells[index].value
        activeDigit = current != 0 ? current : nil
    }

    func canDrop(at index: Int) -> Bool {
        guard state == .playing, cells.indices.contains(index) else { return false }
        return notesMode ? canEditNotes(at: index) : canOverwrite(at: index)
    }

    func toggleNotesMode() {
        guard state == .playing else { return }
        notesMode.toggle()
        Haptics.impact(.light)
        persistCurrentGame(autoResumeOnLaunch: true)
    }

    func eraseSelection() {
        guard canEraseSelection, let index = selectedIndex else { return }
        pushHistory()
        cells[index].value = 0
        cells[index].notes = 0
        activeDigit = nil
        Haptics.impact(.light)
        persistCurrentGame(autoResumeOnLaunch: true)
    }

    func undo() {
        guard state == .playing, let previous = history.popLast() else { return }
        cells = previous
        Haptics.impact(.light)
        persistCurrentGame(autoResumeOnLaunch: true)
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
        showingCompletionAd = false
        state = .playing
        startTimer()
        persistCurrentGame(autoResumeOnLaunch: true)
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
            if isMistakeLimitActive && mistakes >= maxMistakes {
                finishLost(.mistakes)
            } else {
                persistCurrentGame(autoResumeOnLaunch: true)
            }
            return
        }

        Haptics.impact(.medium)
        checkCompletion()
        if state == .playing {
            persistCurrentGame(autoResumeOnLaunch: true)
        }
    }

    private func toggleNote(_ digit: Int, at index: Int) {
        pushHistory()
        cells[index].notes ^= (1 << digit)
        Haptics.impact(.light)
        persistCurrentGame(autoResumeOnLaunch: true)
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
        clearSavedGame()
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
        completionAdMessage = Self.adMessages.randomElement() ?? Self.adMessages[0]
        showingCompletionAd = true
        Haptics.notify(.success)
    }

    private func finishLost(_ reason: LossReason) {
        stopTimer()
        clearSavedGame()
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
        } else {
            persistCurrentGame(autoResumeOnLaunch: true)
        }
    }

    // MARK: Persistencia automática

    private func persistCurrentGame(autoResumeOnLaunch: Bool) {
        guard cells.count == 81, initialCells.count == 81, solution.count == 81 else { return }
        guard state == .playing || state == .paused else { return }

        let saved = SavedGame(
            difficultyRaw: difficulty.rawValue,
            modeRaw: mode.rawValue,
            limitMistakes: limitMistakes,
            showTimer: showTimer,
            cells: cells,
            initialCells: initialCells,
            solution: solution,
            history: Array(history.suffix(Self.maxPersistedHistory)),
            mistakes: mistakes,
            elapsed: elapsed,
            notesMode: notesMode,
            selectedIndex: selectedIndex,
            activeDigit: activeDigit,
            shouldAutoResumeOnLaunch: autoResumeOnLaunch,
            updatedAt: Date()
        )
        savedGamePreview = saved
        GameStorage.save(saved)
    }

    private func clearSavedGame() {
        savedGamePreview = nil
        GameStorage.clear()
    }

    private func restoreSavedGameIfAvailable() {
        guard let saved = GameStorage.load() else { return }
        savedGamePreview = saved
        if saved.shouldAutoResumeOnLaunch {
            applySavedGame(saved, autoEnterGame: true)
        }
    }

    private func applySavedGame(_ saved: SavedGame, autoEnterGame: Bool) {
        stopTimer()
        generationTask?.cancel()
        generationTask = nil

        difficulty = saved.difficulty
        mode = saved.mode
        limitMistakes = saved.limitMistakes
        showTimer = saved.showTimer
        cells = saved.cells
        initialCells = saved.initialCells
        solution = saved.solution
        history = saved.history
        mistakes = saved.mistakes
        elapsed = saved.elapsed
        notesMode = saved.notesMode
        selectedIndex = saved.selectedIndex
        activeDigit = saved.activeDigit
        summary = nil
        showingCompletionAd = false

        if autoEnterGame {
            isInGame = true
            state = .playing
            startTimer()
            persistCurrentGame(autoResumeOnLaunch: true)
        }
    }

    private func observeAppLifecycle() {
        let center = NotificationCenter.default
        let resign = center.addObserver(
            forName: UIApplication.willResignActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleAppTerminationOrBackground()
        }
        let terminate = center.addObserver(
            forName: UIApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleAppTerminationOrBackground()
        }
        lifecycleObservers = [resign, terminate]
    }

    private func handleAppTerminationOrBackground() {
        guard isInGame, state == .playing || state == .paused else { return }
        persistCurrentGame(autoResumeOnLaunch: true)
    }

    deinit {
        timer?.invalidate()
        for observer in lifecycleObservers {
            NotificationCenter.default.removeObserver(observer)
        }
    }
}
