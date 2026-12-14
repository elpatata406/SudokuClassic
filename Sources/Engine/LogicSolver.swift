import Foundation

/// Técnicas "humanas", de menor a mayor dificultad.
enum Technique: Int, Comparable {
    case nakedSingle = 1      // única opción en una casilla
    case hiddenSingle         // único lugar posible de un número en fila/columna/bloque
    case lockedCandidates     // pares/tríos apuntando y reducción bloque-línea
    case nakedPair            // dos casillas con los mismos 2 candidatos
    case xWing                // patrón rectangular de un candidato
    case guessing             // las técnicas anteriores no bastan

    static func < (lhs: Technique, rhs: Technique) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// Resuelve un puzzle como lo haría una persona (aplicando siempre la técnica más sencilla disponible)
/// y devuelve la técnica más difícil que ha hecho falta. Se usa para CALIFICAR la dificultad real.
struct LogicSolver {
    private static let allCandidates = 0x3FE

    private var values = [Int](repeating: 0, count: 81)
    private var candidates = [Int](repeating: LogicSolver.allCandidates, count: 81)

    init(grid: [Int]) {
        for i in 0..<81 where grid[i] != 0 {
            place(i, grid[i])
        }
    }

    /// Devuelve la técnica más difícil necesaria (`.guessing` si no se logra resolver con lógica).
    static func grade(_ grid: [Int]) -> Technique {
        var solver = LogicSolver(grid: grid)
        var hardest = Technique.nakedSingle

        while !solver.isSolved {
            if solver.applyNakedSingles() { continue }
            if solver.applyHiddenSingles() { hardest = max(hardest, .hiddenSingle); continue }
            if solver.applyLockedCandidates() { hardest = max(hardest, .lockedCandidates); continue }
            if solver.applyNakedPairs() { hardest = max(hardest, .nakedPair); continue }
            if solver.applyXWing() { hardest = max(hardest, .xWing); continue }
            return .guessing
        }
        return hardest
    }

    private var isSolved: Bool {
        !values.contains(0)
    }

    private mutating func place(_ index: Int, _ digit: Int) {
        values[index] = digit
        candidates[index] = 0
        let bit = 1 << digit
        for peer in SudokuGeometry.peers[index] {
            candidates[peer] &= ~bit
        }
    }

    // MARK: Técnicas

    private mutating func applyNakedSingles() -> Bool {
        var progress = false
        for i in 0..<81 where values[i] == 0 {
            let mask = candidates[i]
            if mask != 0 && mask & (mask - 1) == 0 {
                place(i, mask.trailingZeroBitCount)
                progress = true
            }
        }
        return progress
    }

    private mutating func applyHiddenSingles() -> Bool {
        var progress = false
        for unit in SudokuGeometry.units {
            for digit in 1...9 {
                let bit = 1 << digit
                var count = 0
                var position = -1
                for i in unit where candidates[i] & bit != 0 {
                    count += 1
                    position = i
                }
                if count == 1 {
                    place(position, digit)
                    progress = true
                }
            }
        }
        return progress
    }

    private mutating func applyLockedCandidates() -> Bool {
        var progress = false
        let units = SudokuGeometry.units

        // Pointing: los candidatos de un número en un bloque están alineados -> se quitan del resto de la línea.
        for b in 18..<27 {
            let box = units[b]
            for digit in 1...9 {
                let bit = 1 << digit
                let spots = box.filter { candidates[$0] & bit != 0 }
                if spots.count < 2 { continue }

                let rows = Set(spots.map { SudokuGeometry.row($0) })
                let cols = Set(spots.map { SudokuGeometry.col($0) })

                let boxIndex = b - 18

                if rows.count == 1, let r = rows.first {
                    for i in units[r] {
                        if SudokuGeometry.box(i) == boxIndex { continue }
                        if candidates[i] & bit != 0 {
                            candidates[i] &= ~bit
                            progress = true
                        }
                    }
                }
                if cols.count == 1, let c = cols.first {
                    for i in units[9 + c] {
                        if SudokuGeometry.box(i) == boxIndex { continue }
                        if candidates[i] & bit != 0 {
                            candidates[i] &= ~bit
                            progress = true
                        }
                    }
                }
            }
        }

        // Claiming: los candidatos de una fila/columna caen todos en un bloque -> se quitan del resto del bloque.
        for u in 0..<18 {
            let line = units[u]
            for digit in 1...9 {
                let bit = 1 << digit
                let spots = line.filter { candidates[$0] & bit != 0 }
                if spots.count < 2 { continue }

                let boxes = Set(spots.map { SudokuGeometry.box($0) })
                if boxes.count == 1, let bx = boxes.first {
                    for i in units[18 + bx] {
                        if line.contains(i) { continue }
                        if candidates[i] & bit != 0 {
                            candidates[i] &= ~bit
                            progress = true
                        }
                    }
                }
            }
        }
        return progress
    }

    private mutating func applyNakedPairs() -> Bool {
        var progress = false
        for unit in SudokuGeometry.units {
            for a in 0..<8 {
                let first = unit[a]
                let pair = candidates[first]
                guard pair.nonzeroBitCount == 2 else { continue }

                for b in (a + 1)..<9 {
                    let second = unit[b]
                    guard candidates[second] == pair else { continue }

                    for other in unit {
                        if other == first || other == second { continue }
                        if candidates[other] & pair != 0 {
                            candidates[other] &= ~pair
                            progress = true
                        }
                    }
                }
            }
        }
        return progress
    }

    private mutating func applyXWing() -> Bool {
        var progress = false
        let units = SudokuGeometry.units

        for digit in 1...9 {
            let bit = 1 << digit

            // Por filas: dos filas donde el número solo cabe en las mismas dos columnas.
            for r1 in 0..<8 {
                let cols1 = units[r1].filter { candidates[$0] & bit != 0 }.map { SudokuGeometry.col($0) }
                guard cols1.count == 2 else { continue }

                for r2 in (r1 + 1)..<9 {
                    let cols2 = units[r2].filter { candidates[$0] & bit != 0 }.map { SudokuGeometry.col($0) }
                    guard cols2 == cols1 else { continue }

                    for c in cols1 {
                        for r in 0..<9 {
                            if r == r1 || r == r2 { continue }
                            let index = r * 9 + c
                            if candidates[index] & bit != 0 {
                                candidates[index] &= ~bit
                                progress = true
                            }
                        }
                    }
                }
            }

            // Por columnas: dos columnas donde el número solo cabe en las mismas dos filas.
            for c1 in 0..<8 {
                let rows1 = units[9 + c1].filter { candidates[$0] & bit != 0 }.map { SudokuGeometry.row($0) }
                guard rows1.count == 2 else { continue }

                for c2 in (c1 + 1)..<9 {
                    let rows2 = units[9 + c2].filter { candidates[$0] & bit != 0 }.map { SudokuGeometry.row($0) }
                    guard rows2 == rows1 else { continue }

                    for r in rows1 {
                        for c in 0..<9 {
                            if c == c1 || c == c2 { continue }
                            let index = r * 9 + c
                            if candidates[index] & bit != 0 {
                                candidates[index] &= ~bit
                                progress = true
                            }
                        }
                    }
                }
            }
        }
        return progress
    }
}
