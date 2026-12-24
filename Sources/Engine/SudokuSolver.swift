import Foundation

/// Solucionador por backtracking con máscaras de bits y heurística MRV
/// (se elige siempre la casilla con menos candidatos).
///
/// Es la pieza que GARANTIZA matemáticamente la solución única:
/// el generador solo quita una pista si `countSolutions` sigue devolviendo exactamente 1.
enum SudokuSolver {

    /// Cuenta soluciones (se detiene al llegar a `limit`). Devuelve 0 si las pistas se contradicen.
    static func countSolutions(of grid: [Int], limit: Int = 2) -> Int {
        guard var search = Backtracker(grid: grid, limit: limit, randomize: false) else { return 0 }
        search.run()
        return search.solutions
    }

    /// Devuelve una solución del tablero (o `nil` si no tiene).
    static func solve(_ grid: [Int]) -> [Int]? {
        guard var search = Backtracker(grid: grid, limit: 1, randomize: false) else { return nil }
        search.run()
        return search.firstSolution
    }

    /// Genera un tablero completo y válido, distinto cada vez.
    static func randomSolution() -> [Int] {
        let empty = [Int](repeating: 0, count: 81)
        guard var search = Backtracker(grid: empty, limit: 1, randomize: true) else { return empty }
        search.run()
        return search.firstSolution ?? empty
    }

    /// Valida matemáticamente que un tablero resuelto cumpla todas las reglas del Sudoku (1...9 en filas, columnas y bloques).
    static func isValidSolution(_ grid: [Int]) -> Bool {
        guard grid.count == 81 else { return false }
        var rowMask = [Int](repeating: 0, count: 9)
        var colMask = [Int](repeating: 0, count: 9)
        var boxMask = [Int](repeating: 0, count: 9)

        for i in 0..<81 {
            let digit = grid[i]
            guard (1...9).contains(digit) else { return false }
            let bit = 1 << digit
            let r = i / 9
            let c = i % 9
            let b = SudokuGeometry.box(i)
            if (rowMask[r] | colMask[c] | boxMask[b]) & bit != 0 { return false }
            rowMask[r] |= bit
            colMask[c] |= bit
            boxMask[b] |= bit
        }
        return true
    }

    /// Comprueba que el puzzle coincida con su solución en todas las pistas y tenga solución única.
    static func isValidUniquePuzzle(_ puzzle: [Int], solution: [Int]) -> Bool {
        guard puzzle.count == 81, isValidSolution(solution) else { return false }
        for i in 0..<81 where puzzle[i] != 0 {
            if puzzle[i] != solution[i] { return false }
        }
        return countSolutions(of: puzzle, limit: 2) == 1
    }

    /// Métricas de dificultad en búsqueda MRV (bifurcaciones y callejones sin salida).
    static func difficultyMetrics(of grid: [Int]) -> (guesses: Int, backtracks: Int) {
        guard var search = Backtracker(grid: grid, limit: 1, randomize: false) else { return (0, 0) }
        search.run()
        return (search.guesses, search.backtracks)
    }

    /// Número de bifurcaciones/conjeturas necesarias para encontrar la solución con MRV.
    static func guessCount(of grid: [Int]) -> Int {
        difficultyMetrics(of: grid).guesses
    }
}

// MARK: - Implementación

private struct Backtracker {
    private(set) var solutions = 0
    private(set) var firstSolution: [Int]?
    private(set) var guesses = 0
    private(set) var backtracks = 0

    private var cells = [Int](repeating: 0, count: 81)
    private var rowMask = [Int](repeating: 0, count: 9)
    private var colMask = [Int](repeating: 0, count: 9)
    private var boxMask = [Int](repeating: 0, count: 9)
    private let limit: Int
    private let randomize: Bool

    /// Bits 1...9 activados.
    private static let allDigits = 0x3FE

    init?(grid: [Int], limit: Int, randomize: Bool) {
        guard grid.count == 81 else { return nil }
        self.limit = limit
        self.randomize = randomize

        for i in 0..<81 where grid[i] != 0 {
            let digit = grid[i]
            guard (1...9).contains(digit) else { return nil }
            let bit = 1 << digit
            let used = rowMask[i / 9] | colMask[i % 9] | boxMask[SudokuGeometry.box(i)]
            if used & bit != 0 { return nil }   // pistas en conflicto
            place(i, digit)
        }
    }

    mutating func run() {
        search()
    }

    private mutating func place(_ index: Int, _ digit: Int) {
        let bit = 1 << digit
        cells[index] = digit
        rowMask[index / 9] |= bit
        colMask[index % 9] |= bit
        boxMask[SudokuGeometry.box(index)] |= bit
    }

    private mutating func remove(_ index: Int, _ digit: Int) {
        let bit = 1 << digit
        cells[index] = 0
        rowMask[index / 9] &= ~bit
        colMask[index % 9] &= ~bit
        boxMask[SudokuGeometry.box(index)] &= ~bit
    }

    private mutating func search() {
        // 1) Casilla vacía con menos candidatos
        var bestIndex = -1
        var bestMask = 0
        var bestCount = 10

        for i in 0..<81 where cells[i] == 0 {
            let used = rowMask[i / 9] | colMask[i % 9] | boxMask[SudokuGeometry.box(i)]
            let available = ~used & Backtracker.allDigits
            let count = available.nonzeroBitCount
            if count < bestCount {
                bestCount = count
                bestIndex = i
                bestMask = available
                if count <= 1 { break }
            }
        }

        // 2) Tablero lleno = solución encontrada
        if bestIndex == -1 {
            solutions += 1
            if firstSolution == nil { firstSolution = cells }
            return
        }

        // 3) Callejón sin salida
        if bestCount == 0 {
            backtracks += 1
            return
        }

        // 4) Probar candidatos (sin reservar arrays en heap en el camino crítico)
        let candidateCount = bestMask.nonzeroBitCount
        if candidateCount > 1 {
            guesses += candidateCount - 1
        }

        if randomize {
            var digits = [Int]()
            digits.reserveCapacity(candidateCount)
            var mask = bestMask
            while mask != 0 {
                digits.append(mask.trailingZeroBitCount)
                mask &= mask - 1
            }
            digits.shuffle()
            for digit in digits {
                place(bestIndex, digit)
                search()
                remove(bestIndex, digit)
                if solutions >= limit { return }
            }
        } else {
            var mask = bestMask
            while mask != 0 {
                let digit = mask.trailingZeroBitCount
                mask &= mask - 1
                place(bestIndex, digit)
                search()
                remove(bestIndex, digit)
                if solutions >= limit { return }
            }
        }
    }
}
