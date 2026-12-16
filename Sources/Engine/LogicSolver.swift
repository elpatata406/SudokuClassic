import Foundation

/// Técnicas "humanas", de menor a mayor dificultad.
enum Technique: Int, Comparable {
    case nakedSingle = 1      // única opción en una casilla
    case hiddenSingle         // único lugar posible de un número en fila/columna/bloque
    case lockedCandidates     // pares/tríos apuntando y reducción bloque-línea
    case nakedPair            // dos casillas con los mismos 2 candidatos
    case hiddenPair           // dos números limitados a las mismas 2 casillas
    case nakedTriple          // tres casillas que reparten exactamente 3 candidatos
    case hiddenTriple         // tres números limitados a las mismas 3 casillas
    case xWing                // patrón rectangular 2x2 de un candidato
    case skyscraper           // cadena simple de un dígito entre dos filas o columnas
    case xyWing               // pivote bivalor + dos alas que eliminan Z común
    case swordfish            // patrón 3x3 de un candidato
    case guessing             // requiere cadenas avanzadas o bifurcación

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
            if solver.applyHiddenPairs() { hardest = max(hardest, .hiddenPair); continue }
            if solver.applyNakedTriples() { hardest = max(hardest, .nakedTriple); continue }
            if solver.applyHiddenTriples() { hardest = max(hardest, .hiddenTriple); continue }
            if solver.applyXWing() { hardest = max(hardest, .xWing); continue }
            if solver.applySkyscraper() { hardest = max(hardest, .skyscraper); continue }
            if solver.applyXYWing() { hardest = max(hardest, .xyWing); continue }
            if solver.applySwordfish() { hardest = max(hardest, .swordfish); continue }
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

    private mutating func applyHiddenPairs() -> Bool {
        var progress = false
        for unit in SudokuGeometry.units {
            var spotsByDigit = [(digit: Int, pair: [Int])]()
            for digit in 1...9 {
                let bit = 1 << digit
                var spots = [Int]()
                for i in unit where values[i] == 0 && (candidates[i] & bit != 0) {
                    spots.append(i)
                }
                if spots.count == 2 {
                    spotsByDigit.append((digit, spots))
                }
            }
            guard spotsByDigit.count >= 2 else { continue }
            for a in 0..<(spotsByDigit.count - 1) {
                for b in (a + 1)..<spotsByDigit.count {
                    guard spotsByDigit[a].pair == spotsByDigit[b].pair else { continue }
                    let keep = (1 << spotsByDigit[a].digit) | (1 << spotsByDigit[b].digit)
                    for idx in spotsByDigit[a].pair {
                        if (candidates[idx] & ~keep) != 0 {
                            candidates[idx] &= keep
                            progress = true
                        }
                    }
                }
            }
        }
        return progress
    }

    private mutating func applyNakedTriples() -> Bool {
        var progress = false
        for unit in SudokuGeometry.units {
            let empties = unit.filter { values[$0] == 0 && candidates[$0] != 0 }
            guard empties.count >= 4 else { continue }

            for i in 0..<(empties.count - 2) {
                let c1 = empties[i]
                guard candidates[c1].nonzeroBitCount <= 3 else { continue }
                for j in (i + 1)..<(empties.count - 1) {
                    let c2 = empties[j]
                    guard candidates[c2].nonzeroBitCount <= 3 else { continue }
                    let u12 = candidates[c1] | candidates[c2]
                    guard u12.nonzeroBitCount <= 3 else { continue }
                    for k in (j + 1)..<empties.count {
                        let c3 = empties[k]
                        guard candidates[c3].nonzeroBitCount <= 3 else { continue }
                        let union = u12 | candidates[c3]
                        guard union.nonzeroBitCount == 3 else { continue }

                        for other in empties {
                            if other == c1 || other == c2 || other == c3 { continue }
                            if (candidates[other] & union) != 0 {
                                candidates[other] &= ~union
                                progress = true
                            }
                        }
                    }
                }
            }
        }
        return progress
    }

    private mutating func applyHiddenTriples() -> Bool {
        var progress = false
        for unit in SudokuGeometry.units {
            var spotsByDigit = [(digit: Int, spots: Set<Int>)]()
            for digit in 1...9 {
                let bit = 1 << digit
                var spots = Set<Int>()
                for i in unit where values[i] == 0 && (candidates[i] & bit != 0) {
                    spots.insert(i)
                }
                if (2...3).contains(spots.count) {
                    spotsByDigit.append((digit, spots))
                }
            }
            guard spotsByDigit.count >= 3 else { continue }

            for a in 0..<(spotsByDigit.count - 2) {
                for b in (a + 1)..<(spotsByDigit.count - 1) {
                    let u12 = spotsByDigit[a].spots.union(spotsByDigit[b].spots)
                    guard u12.count <= 3 else { continue }
                    for c in (b + 1)..<spotsByDigit.count {
                        let union = u12.union(spotsByDigit[c].spots)
                        guard union.count == 3 else { continue }
                        let keep = (1 << spotsByDigit[a].digit)
                            | (1 << spotsByDigit[b].digit)
                            | (1 << spotsByDigit[c].digit)
                        for idx in union where (candidates[idx] & ~keep) != 0 {
                            candidates[idx] &= keep
                            progress = true
                        }
                    }
                }
            }
        }
        return progress
    }

    private mutating func applySkyscraper() -> Bool {
        var progress = false
        let units = SudokuGeometry.units

        for digit in 1...9 {
            let bit = 1 << digit

            // Por filas: dos filas con exactamente 2 candidatos que comparten 1 columna.
            var rowPairs = [(row: Int, cols: [Int])]()
            for r in 0..<9 {
                let cols = units[r].filter { values[$0] == 0 && (candidates[$0] & bit != 0) }.map { SudokuGeometry.col($0) }
                if cols.count == 2 {
                    rowPairs.append((r, cols))
                }
            }
            if rowPairs.count >= 2 {
                for i in 0..<(rowPairs.count - 1) {
                    for j in (i + 1)..<rowPairs.count {
                        let r1 = rowPairs[i], r2 = rowPairs[j]
                        let c1 = Set(r1.cols), c2 = Set(r2.cols)
                        let shared = c1.intersection(c2)
                        guard shared.count == 1,
                              let endCol1 = c1.subtracting(shared).first,
                              let endCol2 = c2.subtracting(shared).first else { continue }

                        let roof1 = r1.row * 9 + endCol1
                        let roof2 = r2.row * 9 + endCol2
                        for target in SudokuGeometry.peers[roof1] where values[target] == 0 {
                            guard SudokuGeometry.peerSets[roof2].contains(target) else { continue }
                            if (candidates[target] & bit) != 0 {
                                candidates[target] &= ~bit
                                progress = true
                            }
                        }
                    }
                }
            }

            // Por columnas: dos columnas con exactamente 2 candidatos que comparten 1 fila.
            var colPairs = [(col: Int, rows: [Int])]()
            for c in 0..<9 {
                let rows = units[9 + c].filter { values[$0] == 0 && (candidates[$0] & bit != 0) }.map { SudokuGeometry.row($0) }
                if rows.count == 2 {
                    colPairs.append((c, rows))
                }
            }
            if colPairs.count >= 2 {
                for i in 0..<(colPairs.count - 1) {
                    for j in (i + 1)..<colPairs.count {
                        let c1 = colPairs[i], c2 = colPairs[j]
                        let r1 = Set(c1.rows), r2 = Set(c2.rows)
                        let shared = r1.intersection(r2)
                        guard shared.count == 1,
                              let endRow1 = r1.subtracting(shared).first,
                              let endRow2 = r2.subtracting(shared).first else { continue }

                        let roof1 = endRow1 * 9 + c1.col
                        let roof2 = endRow2 * 9 + c2.col
                        for target in SudokuGeometry.peers[roof1] where values[target] == 0 {
                            guard SudokuGeometry.peerSets[roof2].contains(target) else { continue }
                            if (candidates[target] & bit) != 0 {
                                candidates[target] &= ~bit
                                progress = true
                            }
                        }
                    }
                }
            }
        }
        return progress
    }

    private mutating func applyXYWing() -> Bool {
        var progress = false
        for p in 0..<81 where values[p] == 0 && candidates[p].nonzeroBitCount == 2 {
            let pMask = candidates[p]
            let x = pMask.trailingZeroBitCount
            let y = (pMask & ~(1 << x)).trailingZeroBitCount
            let bitX = 1 << x
            let bitY = 1 << y

            var wingsX = [Int]()
            var wingsY = [Int]()

            for peer in SudokuGeometry.peers[p] where values[peer] == 0 && candidates[peer].nonzeroBitCount == 2 {
                let mask = candidates[peer]
                let shared = mask & pMask
                if shared == bitX {
                    wingsX.append(peer)
                } else if shared == bitY {
                    wingsY.append(peer)
                }
            }

            for wx in wingsX {
                let zBit = candidates[wx] & ~bitX
                for wy in wingsY where wx != wy {
                    guard (candidates[wy] & ~bitY) == zBit else { continue }
                    for target in SudokuGeometry.peers[wx] where target != p && values[target] == 0 {
                        guard SudokuGeometry.peerSets[wy].contains(target) else { continue }
                        if (candidates[target] & zBit) != 0 {
                            candidates[target] &= ~zBit
                            progress = true
                        }
                    }
                }
            }
        }
        return progress
    }

    private mutating func applySwordfish() -> Bool {
        var progress = false
        let units = SudokuGeometry.units

        for digit in 1...9 {
            let bit = 1 << digit

            // Por filas
            var rowCandidates = [(row: Int, cols: Set<Int>)]()
            for r in 0..<9 {
                let cols = Set(units[r].filter { candidates[$0] & bit != 0 }.map { SudokuGeometry.col($0) })
                if (2...3).contains(cols.count) {
                    rowCandidates.append((r, cols))
                }
            }
            if rowCandidates.count >= 3 {
                for a in 0..<(rowCandidates.count - 2) {
                    for b in (a + 1)..<(rowCandidates.count - 1) {
                        for c in (b + 1)..<rowCandidates.count {
                            let unionCols = rowCandidates[a].cols
                                .union(rowCandidates[b].cols)
                                .union(rowCandidates[c].cols)
                            guard unionCols.count == 3 else { continue }
                            let r1 = rowCandidates[a].row
                            let r2 = rowCandidates[b].row
                            let r3 = rowCandidates[c].row
                            for col in unionCols {
                                for r in 0..<9 where r != r1 && r != r2 && r != r3 {
                                    let idx = r * 9 + col
                                    if (candidates[idx] & bit) != 0 {
                                        candidates[idx] &= ~bit
                                        progress = true
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Por columnas
            var colCandidates = [(col: Int, rows: Set<Int>)]()
            for c in 0..<9 {
                let rows = Set(units[9 + c].filter { candidates[$0] & bit != 0 }.map { SudokuGeometry.row($0) })
                if (2...3).contains(rows.count) {
                    colCandidates.append((c, rows))
                }
            }
            if colCandidates.count >= 3 {
                for a in 0..<(colCandidates.count - 2) {
                    for b in (a + 1)..<(colCandidates.count - 1) {
                        for c in (b + 1)..<colCandidates.count {
                            let unionRows = colCandidates[a].rows
                                .union(colCandidates[b].rows)
                                .union(colCandidates[c].rows)
                            guard unionRows.count == 3 else { continue }
                            let c1 = colCandidates[a].col
                            let c2 = colCandidates[b].col
                            let c3 = colCandidates[c].col
                            for row in unionRows {
                                for col in 0..<9 where col != c1 && col != c2 && col != c3 {
                                    let idx = row * 9 + col
                                    if (candidates[idx] & bit) != 0 {
                                        candidates[idx] &= ~bit
                                        progress = true
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        return progress
    }
}
