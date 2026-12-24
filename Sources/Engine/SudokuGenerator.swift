import Foundation

struct GeneratedPuzzle {
    let puzzle: [Int]       // 0 = casilla vacía
    let solution: [Int]
    let technique: Technique
    let backtracks: Int
    let logicScore: Int
    let grade: LogicGrade

    var clues: Int {
        puzzle.reduce(0) { $0 + ($1 == 0 ? 0 : 1) }
    }
}

/// Patrones estructurales de excavación inspirados en libros y prensa clásica de Sudoku
/// (simetría rotacional 180°, cruz central, marcos, bandas escasas y reducción de dígitos).
/// No copian tableros existentes: solo guían el orden en que se eliminan pistas sobre
/// soluciones aleatorias originales, verificando siempre unicidad matemática (`countSolutions == 1`).
private enum DiggingPattern: CaseIterable {
    case rotational180
    case orthogonalMirror
    case diagonalCross
    case hollowFrame
    case digitStarvation
    case sparseBoxes
}

/// Generador infinito, local y sin conexión.
///
/// 1. Crea un tablero completo aleatorio (backtracking MRV con orden de dígitos aleatorio).
/// 2. "Cava" casillas siguiendo patrones clásicos de libros/webs de Sudoku y solo mantiene
///    el hueco si la solución sigue siendo ÚNICA.
/// 3. En niveles medios-extremos aplica búsqueda local dirigida para minimizar pistas,
///    forzar escasez de dígitos y maximizar profundidad lógica/MRV.
/// 4. Califica el resultado con `LogicSolver.evaluate` y repite hasta cumplir los requisitos del nivel.
enum SudokuGenerator {

    static func generate(difficulty: Difficulty, isCancelled: () -> Bool = { false }) -> GeneratedPuzzle {
        let deadline = Date().addingTimeInterval(difficulty.generationBudget)
        var best: GeneratedPuzzle?
        var bestDistance = Int.max
        var bestScore = -1
        var bestBacktracks = -1

        repeat {
            if isCancelled() { break }
            let candidate = makeCandidate(difficulty: difficulty, isCancelled: isCancelled)
            let distance = difficulty.distance(
                clues: candidate.clues,
                grade: candidate.grade,
                backtracks: candidate.backtracks
            )

            if distance == 0 {
                if SudokuSolver.isValidUniquePuzzle(candidate.puzzle, solution: candidate.solution) {
                    return candidate
                }
                continue
            }

            let isBetter = distance < bestDistance
                || (distance == bestDistance && candidate.backtracks > bestBacktracks)
                || (distance == bestDistance && candidate.backtracks == bestBacktracks && candidate.logicScore > bestScore)

            if isBetter && SudokuSolver.isValidUniquePuzzle(candidate.puzzle, solution: candidate.solution) {
                best = candidate
                bestDistance = distance
                bestScore = candidate.logicScore
                bestBacktracks = candidate.backtracks
            }
        } while Date() < deadline && !isCancelled()

        if let best = best {
            return best
        }

        // Respaldo garantizado matemáticamente válido y de solución única (si no se canceló).
        if isCancelled() {
            return makeCandidate(difficulty: difficulty, isCancelled: isCancelled)
        }
        return makeCandidate(difficulty: difficulty, isCancelled: { false })
    }

    private static func makeCandidate(difficulty: Difficulty, isCancelled: () -> Bool) -> GeneratedPuzzle {
        let solution = SudokuSolver.randomSolution()
        var puzzle = solution
        var clues = 81
        let target = difficulty.clueRange.lowerBound
        let pattern = choosePattern(for: difficulty)

        // Fase 1: excavación guiada por patrón clásico manteniendo solución única.
        if pattern == .rotational180 && difficulty.rawValue <= Difficulty.superHard.rawValue {
            clues = digSymmetricPairs(
                puzzle: &puzzle,
                clues: clues,
                target: target,
                pairOf: { 80 - $0 },
                isCancelled: isCancelled
            )
        } else if pattern == .orthogonalMirror && difficulty.rawValue <= Difficulty.hard.rawValue {
            clues = digSymmetricPairs(
                puzzle: &puzzle,
                clues: clues,
                target: target,
                pairOf: { idx in
                    let r = idx / 9
                    let c = idx % 9
                    return r * 9 + (8 - c)
                },
                isCancelled: isCancelled
            )
        } else {
            let order = removalOrder(for: pattern, solution: solution)
            clues = digInOrder(
                puzzle: &puzzle,
                clues: clues,
                target: target,
                order: order,
                isCancelled: isCancelled
            )
        }

        // Fase 1b: si el patrón simétrico dejó demasiadas pistas, termina de excavar casillas sueltas.
        if clues > target && !isCancelled() {
            let remainder = removalOrder(for: .digitStarvation, solution: solution)
                .filter { puzzle[$0] != 0 }
            clues = digInOrder(
                puzzle: &puzzle,
                clues: clues,
                target: target,
                order: remainder,
                isCancelled: isCancelled
            )
        }

        var grade = LogicSolver.evaluate(puzzle)
        var backtracks = grade.hardest == .guessing ? SudokuSolver.difficultyMetrics(of: puzzle).backtracks : 0

        // Fase 2: endurecimiento por búsqueda local dirigida para niveles exigentes.
        if difficulty.rawValue >= Difficulty.medium.rawValue && !isCancelled() {
            let maxAttempts: Int
            switch difficulty {
            case .medium: maxAttempts = 2
            case .hard: maxAttempts = 3
            case .superHard: maxAttempts = 4
            case .ultraHard: maxAttempts = 5
            case .impossible: maxAttempts = 6
            case .megaImpossible: maxAttempts = 8
            default: maxAttempts = 0
            }

            var currentDistance = difficulty.distance(clues: clues, grade: grade, backtracks: backtracks)

            for attempt in 0..<maxAttempts {
                if isCancelled() || currentDistance == 0 { break }

                var trial = puzzle
                var trialClues = clues

                // Restaura unas pocas casillas (más en niveles altos para abrir ramas distintas)
                // y vuelve a excavar priorizando escasez de dígitos y bloques densos.
                let empties = (0..<81).filter { trial[$0] == 0 }.shuffled()
                guard empties.count >= 2 else { break }

                let restoreCount = min(difficulty.rawValue >= Difficulty.impossible.rawValue ? 3 : 2, empties.count)
                for i in 0..<restoreCount {
                    let idx = empties[i]
                    trial[idx] = solution[idx]
                }
                trialClues += restoreCount

                let nextPattern: DiggingPattern = (attempt % 2 == 0) ? .digitStarvation : .sparseBoxes
                let reDigOrder = removalOrder(for: nextPattern, solution: solution)
                    .filter { trial[$0] != 0 }
                trialClues = digInOrder(
                    puzzle: &trial,
                    clues: trialClues,
                    target: target,
                    order: reDigOrder,
                    isCancelled: isCancelled
                )

                let trialGrade = LogicSolver.evaluate(trial)
                let trialBacktracks = trialGrade.hardest == .guessing
                    ? SudokuSolver.difficultyMetrics(of: trial).backtracks
                    : 0
                let trialDistance = difficulty.distance(
                    clues: trialClues,
                    grade: trialGrade,
                    backtracks: trialBacktracks
                )

                let isBetter = trialDistance < currentDistance
                    || (trialDistance == currentDistance && trialBacktracks > backtracks)
                    || (trialDistance == currentDistance && trialBacktracks == backtracks && trialGrade.score > grade.score)
                    || (trialDistance == currentDistance && trialBacktracks == backtracks && trialGrade.score == grade.score && trialClues < clues)

                if isBetter {
                    puzzle = trial
                    clues = trialClues
                    grade = trialGrade
                    backtracks = trialBacktracks
                    currentDistance = trialDistance
                }
            }
        }

        return GeneratedPuzzle(
            puzzle: puzzle,
            solution: solution,
            technique: grade.hardest,
            backtracks: backtracks,
            logicScore: grade.score,
            grade: grade
        )
    }

    // MARK: - Estrategias de excavación

    private static func choosePattern(for difficulty: Difficulty) -> DiggingPattern {
        let roll = Int.random(in: 0..<100)
        switch difficulty {
        case .superEasy, .easy:
            return roll < 60 ? .rotational180 : .orthogonalMirror
        case .medium:
            if roll < 45 { return .rotational180 }
            if roll < 75 { return .hollowFrame }
            return .orthogonalMirror
        case .hard:
            if roll < 35 { return .rotational180 }
            if roll < 65 { return .digitStarvation }
            return .diagonalCross
        case .superHard:
            if roll < 30 { return .rotational180 }
            if roll < 65 { return .digitStarvation }
            return .sparseBoxes
        case .ultraHard:
            if roll < 45 { return .digitStarvation }
            if roll < 75 { return .sparseBoxes }
            return .diagonalCross
        case .impossible, .megaImpossible:
            if roll < 50 { return .digitStarvation }
            if roll < 85 { return .sparseBoxes }
            return .hollowFrame
        }
    }

    private static func digSymmetricPairs(
        puzzle: inout [Int],
        clues initialClues: Int,
        target: Int,
        pairOf: (Int) -> Int,
        isCancelled: () -> Bool
    ) -> Int {
        var clues = initialClues
        var visited = [Bool](repeating: false, count: 81)

        for idx in (0..<81).shuffled() {
            if isCancelled() || clues <= target { break }
            if visited[idx] || puzzle[idx] == 0 { continue }

            let mirror = pairOf(idx)
            visited[idx] = true
            visited[mirror] = true

            if mirror == idx {
                let backup = puzzle[idx]
                puzzle[idx] = 0
                if SudokuSolver.countSolutions(of: puzzle, limit: 2) == 1 {
                    clues -= 1
                } else {
                    puzzle[idx] = backup
                }
            } else {
                guard puzzle[mirror] != 0 else { continue }
                guard clues - 2 >= target else { continue }
                let backupA = puzzle[idx]
                let backupB = puzzle[mirror]
                puzzle[idx] = 0
                puzzle[mirror] = 0
                if SudokuSolver.countSolutions(of: puzzle, limit: 2) == 1 {
                    clues -= 2
                } else {
                    puzzle[idx] = backupA
                    puzzle[mirror] = backupB
                }
            }
        }
        return clues
    }

    private static func digInOrder(
        puzzle: inout [Int],
        clues initialClues: Int,
        target: Int,
        order: [Int],
        isCancelled: () -> Bool
    ) -> Int {
        var clues = initialClues
        for index in order {
            if isCancelled() || clues <= target { break }
            guard puzzle[index] != 0 else { continue }
            let backup = puzzle[index]
            puzzle[index] = 0
            if SudokuSolver.countSolutions(of: puzzle, limit: 2) == 1 {
                clues -= 1
            } else {
                puzzle[index] = backup
            }
        }
        return clues
    }

    /// Genera un orden de eliminación inspirado en patrones editoriales de Sudoku.
    private static func removalOrder(for pattern: DiggingPattern, solution: [Int]) -> [Int] {
        switch pattern {
        case .rotational180, .orthogonalMirror:
            return (0..<81).shuffled()

        case .diagonalCross:
            // Prioriza vaciar la cruz central y las diagonales (obliga a usar candidatos cruzados).
            return (0..<81).shuffled().sorted { a, b in
                diagonalWeight(a) > diagonalWeight(b)
            }

        case .hollowFrame:
            // Prioriza vaciar el interior dejando pistas en bordes/anillos (efecto marco clásico).
            return (0..<81).shuffled().sorted { a, b in
                frameWeight(a) > frameWeight(b)
            }

        case .digitStarvation:
            // Elige 2-3 dígitos objetivo para vaciar primero y romper hidden singles triviales.
            let digits = (1...9).shuffled()
            let priorityDigits = Set(digits.prefix(3))
            let secondaryDigits = Set(digits.dropFirst(3).prefix(3))
            return (0..<81).shuffled().sorted { a, b in
                let wa = priorityDigits.contains(solution[a]) ? 2 : (secondaryDigits.contains(solution[a]) ? 1 : 0)
                let wb = priorityDigits.contains(solution[b]) ? 2 : (secondaryDigits.contains(solution[b]) ? 1 : 0)
                return wa > wb
            }

        case .sparseBoxes:
            // Prioriza vaciar bloques 3x3 elegidos (crea zonas desiertas típicas de sudokus extremos).
            let boxOrder = (0..<9).shuffled()
            var boxRank = [Int](repeating: 0, count: 9)
            for (rank, box) in boxOrder.enumerated() {
                boxRank[box] = rank
            }
            return (0..<81).shuffled().sorted { a, b in
                boxRank[SudokuGeometry.box(a)] < boxRank[SudokuGeometry.box(b)]
            }
        }
    }

    private static func diagonalWeight(_ index: Int) -> Int {
        let r = index / 9
        let c = index % 9
        var score = 0
        if r == c || r + c == 8 { score += 2 }
        if r == 4 || c == 4 { score += 1 }
        return score
    }

    private static func frameWeight(_ index: Int) -> Int {
        let r = index / 9
        let c = index % 9
        let distEdge = min(min(r, 8 - r), min(c, 8 - c))
        return distEdge >= 2 ? 2 : (distEdge == 1 ? 1 : 0)
    }
}
