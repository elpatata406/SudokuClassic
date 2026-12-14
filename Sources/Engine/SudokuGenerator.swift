import Foundation

struct GeneratedPuzzle {
    let puzzle: [Int]       // 0 = casilla vacía
    let solution: [Int]
    let technique: Technique

    var clues: Int {
        puzzle.reduce(0) { $0 + ($1 == 0 ? 0 : 1) }
    }
}

/// Generador infinito, local y sin conexión.
///
/// 1. Crea un tablero completo aleatorio (backtracking con orden de dígitos aleatorio).
/// 2. "Cava" casillas en orden aleatorio y solo mantiene el hueco si la solución sigue siendo ÚNICA.
/// 3. Califica el resultado con `LogicSolver` y repite hasta cumplir los requisitos del nivel.
enum SudokuGenerator {

    static func generate(difficulty: Difficulty, isCancelled: () -> Bool = { false }) -> GeneratedPuzzle {
        let deadline = Date().addingTimeInterval(difficulty.generationBudget)
        var best: GeneratedPuzzle?
        var bestDistance = Int.max

        repeat {
            let candidate = makeCandidate(difficulty: difficulty)
            let distance = difficulty.distance(clues: candidate.clues, technique: candidate.technique)
            if distance == 0 { return candidate }
            if distance < bestDistance {
                best = candidate
                bestDistance = distance
            }
        } while Date() < deadline && !isCancelled()

        return best ?? makeCandidate(difficulty: difficulty)
    }

    private static func makeCandidate(difficulty: Difficulty) -> GeneratedPuzzle {
        let solution = SudokuSolver.randomSolution()
        var puzzle = solution
        var clues = 81
        let target = difficulty.clueRange.lowerBound

        for index in (0..<81).shuffled() {
            if clues <= target { break }
            let backup = puzzle[index]
            puzzle[index] = 0
            if SudokuSolver.countSolutions(of: puzzle, limit: 2) == 1 {
                clues -= 1
            } else {
                puzzle[index] = backup
            }
        }

        return GeneratedPuzzle(
            puzzle: puzzle,
            solution: solution,
            technique: LogicSolver.grade(puzzle)
        )
    }
}
