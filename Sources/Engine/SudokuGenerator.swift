import Foundation

struct GeneratedPuzzle {
    let puzzle: [Int]       // 0 = casilla vacía
    let solution: [Int]
    let technique: Technique
    let backtracks: Int

    var clues: Int {
        puzzle.reduce(0) { $0 + ($1 == 0 ? 0 : 1) }
    }
}

/// Generador infinito, local y sin conexión.
///
/// 1. Crea un tablero completo aleatorio (backtracking con orden de dígitos aleatorio).
/// 2. "Cava" casillas en orden aleatorio y solo mantiene el hueco si la solución sigue siendo ÚNICA.
/// 3. En niveles extremos aplica búsqueda local para minimizar pistas y maximizar profundidad lógica/MRV.
/// 4. Califica el resultado con `LogicSolver` y repite hasta cumplir los requisitos del nivel.
enum SudokuGenerator {

    static func generate(difficulty: Difficulty, isCancelled: () -> Bool = { false }) -> GeneratedPuzzle {
        let deadline = Date().addingTimeInterval(difficulty.generationBudget)
        var best: GeneratedPuzzle?
        var bestDistance = Int.max
        var bestBacktracks = -1

        repeat {
            if isCancelled() { break }
            let candidate = makeCandidate(difficulty: difficulty, isCancelled: isCancelled)
            let distance = difficulty.distance(
                clues: candidate.clues,
                technique: candidate.technique,
                backtracks: candidate.backtracks
            )
            if distance == 0 { return candidate }
            if distance < bestDistance || (distance == bestDistance && candidate.backtracks > bestBacktracks) {
                best = candidate
                bestDistance = distance
                bestBacktracks = candidate.backtracks
            }
        } while Date() < deadline && !isCancelled()

        return best ?? makeCandidate(difficulty: difficulty, isCancelled: isCancelled)
    }

    private static func makeCandidate(difficulty: Difficulty, isCancelled: () -> Bool) -> GeneratedPuzzle {
        let solution = SudokuSolver.randomSolution()
        var puzzle = solution
        var clues = 81
        let target = difficulty.clueRange.lowerBound

        for index in (0..<81).shuffled() {
            if isCancelled() || clues <= target { break }
            let backup = puzzle[index]
            puzzle[index] = 0
            if SudokuSolver.countSolutions(of: puzzle, limit: 2) == 1 {
                clues -= 1
            } else {
                puzzle[index] = backup
            }
        }

        var technique = LogicSolver.grade(puzzle)
        var backtracks = technique == .guessing ? SudokuSolver.difficultyMetrics(of: puzzle).backtracks : 0

        // En niveles avanzados, intenta mejorar minimalidad y dureza manteniendo solución única.
        if difficulty.rawValue >= Difficulty.hard.rawValue && !isCancelled() {
            let maxAttempts = difficulty.rawValue >= Difficulty.impossible.rawValue ? 5 : 2
            var currentDistance = difficulty.distance(clues: clues, technique: technique, backtracks: backtracks)

            for _ in 0..<maxAttempts {
                if isCancelled() || currentDistance == 0 { break }
                let empties = (0..<81).filter { puzzle[$0] == 0 }.shuffled()
                guard empties.count >= 2 else { break }

                var trial = puzzle
                let restoreCount = min(2, empties.count)
                for i in 0..<restoreCount {
                    let idx = empties[i]
                    trial[idx] = solution[idx]
                }
                var trialClues = clues + restoreCount

                for idx in (0..<81).shuffled() where trial[idx] != 0 {
                    if isCancelled() || trialClues <= target { break }
                    let backup = trial[idx]
                    trial[idx] = 0
                    if SudokuSolver.countSolutions(of: trial, limit: 2) == 1 {
                        trialClues -= 1
                    } else {
                        trial[idx] = backup
                    }
                }

                let trialTechnique = LogicSolver.grade(trial)
                let trialBacktracks = trialTechnique == .guessing
                    ? SudokuSolver.difficultyMetrics(of: trial).backtracks
                    : 0
                let trialDistance = difficulty.distance(
                    clues: trialClues,
                    technique: trialTechnique,
                    backtracks: trialBacktracks
                )

                if trialDistance < currentDistance
                    || (trialDistance == currentDistance && trialBacktracks > backtracks)
                    || (trialDistance == currentDistance && trialBacktracks == backtracks && trialClues < clues) {
                    puzzle = trial
                    clues = trialClues
                    technique = trialTechnique
                    backtracks = trialBacktracks
                    currentDistance = trialDistance
                }
            }
        }

        return GeneratedPuzzle(
            puzzle: puzzle,
            solution: solution,
            technique: technique,
            backtracks: backtracks
        )
    }
}
