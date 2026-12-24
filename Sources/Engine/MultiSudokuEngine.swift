import Foundation

// MARK: - Variantes y dificultades de Multi-Sudoku / Samurai

enum MultiVariant: Int, CaseIterable, Identifiable, Codable {
    case samurai5
    case superSamurai13

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .samurai5: return "Samurai Clásico"
        case .superSamurai13: return "Super Samurai"
        }
    }

    var badge: String {
        switch self {
        case .samurai5: return "5 tableros · 21×21"
        case .superSamurai13: return "13 tableros · 33×33"
        }
    }

    var subtitle: String {
        switch self {
        case .samurai5: return "4 esquinas solapadas · ágil y táctico"
        case .superSamurai13: return "16 intersecciones 3×3 · desafío gigante"
        }
    }

    /// Tamaño total en casillas del lienzo cuadrado.
    var canvasSize: Int {
        switch self {
        case .samurai5: return 21
        case .superSamurai13: return 33
        }
    }

    /// Coordenadas superiores izquierdas (fila, columna) de cada tablero 9×9.
    var gridOrigins: [(row: Int, col: Int)] {
        switch self {
        case .samurai5:
            return [
                (6, 6),    // centro
                (0, 0),    // arriba-izquierda
                (0, 12),   // arriba-derecha
                (12, 0),   // abajo-izquierda
                (12, 12)   // abajo-derecha
            ]
        case .superSamurai13:
            return [
                // 3 superiores
                (0, 0), (0, 12), (0, 24),
                // 2 puentes superiores
                (6, 6), (6, 18),
                // 3 centrales
                (12, 0), (12, 12), (12, 24),
                // 2 puentes inferiores
                (18, 6), (18, 18),
                // 3 inferiores
                (24, 0), (24, 12), (24, 24)
            ]
        }
    }
}

enum MultiDifficulty: Int, CaseIterable, Identifiable, Codable {
    case easy
    case medium
    case hard

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .easy: return "Fácil"
        case .medium: return "Medio"
        case .hard: return "Difícil"
        }
    }

    /// Fracción aproximada de pistas que se conservan sobre las casillas únicas.
    func targetClues(for uniqueCount: Int) -> Int {
        switch self {
        case .easy: return Int(Double(uniqueCount) * 0.54)
        case .medium: return Int(Double(uniqueCount) * 0.46)
        case .hard: return Int(Double(uniqueCount) * 0.40)
        }
    }

    var generationBudget: TimeInterval {
        switch self {
        case .easy: return 1.8
        case .medium: return 2.8
        case .hard: return 4.0
        }
    }

    var maxMistakes: Int {
        switch self {
        case .easy: return 5
        case .medium: return 3
        case .hard: return 2
        }
    }
}

struct MultiCell: Equatable, Codable {
    var value: Int = 0
    var notes: Int = 0
    var isGiven: Bool = false

    func hasNote(_ digit: Int) -> Bool {
        notes & (1 << digit) != 0
    }
}

struct MultiPuzzle: Codable, Equatable {
    let variant: MultiVariant
    let difficulty: MultiDifficulty
    let puzzle: [Int]      // tamaño = layout.uniqueCellCount (0 = vacía, 1...9 = pista)
    let solution: [Int]    // tamaño = layout.uniqueCellCount (1...9)

    var clues: Int {
        puzzle.reduce(0) { $0 + ($1 == 0 ? 0 : 1) }
    }
}

// MARK: - Topología de tableros solapados

/// Grafo precomputado de casillas únicas: garantiza por construcción que
/// toda casilla en una intersección 3×3 comparta exactamente el mismo valor.
final class MultiSudokuLayout {
    static let samurai5 = MultiSudokuLayout(variant: .samurai5)
    static let superSamurai13 = MultiSudokuLayout(variant: .superSamurai13)

    static func layout(for variant: MultiVariant) -> MultiSudokuLayout {
        switch variant {
        case .samurai5: return samurai5
        case .superSamurai13: return superSamurai13
        }
    }

    let variant: MultiVariant
    let canvasSize: Int
    let gridOrigins: [(row: Int, col: Int)]
    let uniqueCellCount: Int

    /// Mapa `(row * canvasSize + col) -> cellID` (-1 si es hueco vacío del lienzo).
    let coordToCellID: [Int]
    /// Coordenadas globales de cada `cellID`.
    let cellCoords: [(row: Int, col: Int)]
    /// Cuántos tableros 9×9 contienen cada `cellID` (2 = región compartida de solapamiento).
    let cellOverlapCount: [Int]
    /// Unidades (filas, columnas y bloques 3×3) de TODOS los subtableros, expresadas en `cellID`.
    let units: [[Int]]
    /// Compañeras únicas (unión de fila/columna/bloque en todos los subtableros que contienen la casilla).
    let peers: [[Int]]
    /// Índices de `cellID` de cada subtablero 9×9 (orden fila×9+col).
    let subgridCellIDs: [[Int]]

    private init(variant: MultiVariant) {
        self.variant = variant
        self.canvasSize = variant.canvasSize
        self.gridOrigins = variant.gridOrigins

        var map = [Int](repeating: -1, count: canvasSize * canvasSize)
        var coords = [(row: Int, col: Int)]()
        var overlap = [Int]()
        var grids = [[Int]]()

        for origin in gridOrigins {
            var local = [Int]()
            local.reserveCapacity(81)
            for lr in 0..<9 {
                for lc in 0..<9 {
                    let gr = origin.row + lr
                    let gc = origin.col + lc
                    let flat = gr * canvasSize + gc
                    let cid: Int
                    if map[flat] == -1 {
                        cid = coords.count
                        map[flat] = cid
                        coords.append((gr, gc))
                        overlap.append(1)
                    } else {
                        cid = map[flat]
                        overlap[cid] += 1
                    }
                    local.append(cid)
                }
            }
            grids.append(local)
        }

        self.coordToCellID = map
        self.cellCoords = coords
        self.cellOverlapCount = overlap
        self.uniqueCellCount = coords.count
        self.subgridCellIDs = grids

        // Recolectar todas las unidades (deduplicadas cuando una caja 3×3 se comparte).
        var uniqueUnitSets = Set<[Int]>()
        var allUnits = [[Int]]()
        var peerSets = [Set<Int>](repeating: [], count: coords.count)

        for grid in grids {
            // 9 filas
            for r in 0..<9 {
                let u = (0..<9).map { grid[r * 9 + $0] }
                if uniqueUnitSets.insert(u.sorted()).inserted {
                    allUnits.append(u)
                }
                for a in u {
                    for b in u where b != a {
                        peerSets[a].insert(b)
                    }
                }
            }
            // 9 columnas
            for c in 0..<9 {
                let u = (0..<9).map { grid[$0 * 9 + c] }
                if uniqueUnitSets.insert(u.sorted()).inserted {
                    allUnits.append(u)
                }
                for a in u {
                    for b in u where b != a {
                        peerSets[a].insert(b)
                    }
                }
            }
            // 9 bloques 3×3
            for b in 0..<9 {
                let sr = (b / 3) * 3
                let sc = (b % 3) * 3
                var u = [Int]()
                u.reserveCapacity(9)
                for dr in 0..<3 {
                    for dc in 0..<3 {
                        u.append(grid[(sr + dr) * 9 + (sc + dc)])
                    }
                }
                if uniqueUnitSets.insert(u.sorted()).inserted {
                    allUnits.append(u)
                }
                for a in u {
                    for bIdx in u where bIdx != a {
                        peerSets[a].insert(bIdx)
                    }
                }
            }
        }

        self.units = allUnits
        self.peers = peerSets.map { Array($0) }
    }

    func cellID(row: Int, col: Int) -> Int? {
        guard (0..<canvasSize).contains(row), (0..<canvasSize).contains(col) else { return nil }
        let id = coordToCellID[row * canvasSize + col]
        return id >= 0 ? id : nil
    }
}

// MARK: - Generador y solucionador Multi-Sudoku

enum MultiSudokuGenerator {
    private static let allDigits = 0x3FE

    /// Valida que todos los subtableros 9×9 cumplan las reglas y que no haya conflictos en solapamientos.
    static func isValidSolution(_ solution: [Int], layout: MultiSudokuLayout) -> Bool {
        guard solution.count == layout.uniqueCellCount else { return false }
        for gridIDs in layout.subgridCellIDs {
            let sub = gridIDs.map { solution[$0] }
            if !SudokuSolver.isValidSolution(sub) { return false }
        }
        return true
    }

    static func generate(
        variant: MultiVariant,
        difficulty: MultiDifficulty,
        isCancelled: () -> Bool = { false }
    ) -> MultiPuzzle {
        let layout = MultiSudokuLayout.layout(for: variant)
        let solution = generateCoherentSolution(for: layout)
        var puzzle = solution

        var clues = layout.uniqueCellCount
        let target = difficulty.targetClues(for: layout.uniqueCellCount)
        let deadline = Date().addingTimeInterval(difficulty.generationBudget)
        let maxNodes = difficulty == .hard ? 2200 : (difficulty == .medium ? 1500 : 1000)

        // Prioriza excavar ligeramente casillas compartidas en Difícil para fomentar
        // la deducción cruzada entre tableros vecinos.
        let order: [Int]
        if difficulty == .hard {
            order = (0..<layout.uniqueCellCount).shuffled().sorted { a, b in
                let oa = layout.cellOverlapCount[a]
                let ob = layout.cellOverlapCount[b]
                if oa != ob && Int.random(in: 0..<3) != 0 {
                    return oa > ob
                }
                return false
            }
        } else {
            order = (0..<layout.uniqueCellCount).shuffled()
        }

        for cid in order {
            if isCancelled() || clues <= target || Date() >= deadline { break }
            let digit = puzzle[cid]
            guard digit != 0 else { continue }

            puzzle[cid] = 0
            if checkUniqueness(of: puzzle, removedCell: cid, removedDigit: digit, layout: layout, maxNodes: maxNodes) {
                clues -= 1
            } else {
                puzzle[cid] = digit
            }
        }

        return MultiPuzzle(variant: variant, difficulty: difficulty, puzzle: puzzle, solution: solution)
    }

    // MARK: Generación coherente garantizada de la solución completa

    private static func generateCoherentSolution(for layout: MultiSudokuLayout) -> [Int] {
        switch layout.variant {
        case .samurai5:
            return generateSamurai5Solution(layout: layout)
        case .superSamurai13:
            return generateSuperSamurai13Solution(layout: layout)
        }
    }

    private static func generateSamurai5Solution(layout: MultiSudokuLayout) -> [Int] {
        while true {
            var sol = [Int](repeating: 0, count: layout.uniqueCellCount)

            // 1) Rellena el tablero central (índice 0).
            let center = SudokuSolver.randomSolution()
            writeSubgrid(center, to: &sol, ids: layout.subgridCellIDs[0])

            // 2) Cada esquina solo tiene 1 bloque 3×3 fijo -> siempre completable independientemente.
            var ok = true
            for gridIdx in 1..<5 {
                let ids = layout.subgridCellIDs[gridIdx]
                let fixed = ids.map { sol[$0] }
                guard let solved = solveSubgrid(fixed) else {
                    ok = false
                    break
                }
                writeSubgrid(solved, to: &sol, ids: ids)
            }

            if ok && isValidSolution(sol, layout: layout) {
                return sol
            }
        }
    }

    private static func generateSuperSamurai13Solution(layout: MultiSudokuLayout) -> [Int] {
        // Índices según `MultiVariant.superSamurai13.gridOrigins`:
        // Primarios (no se solapan entre sí):
        //   P0=0 (0,0),  P1=1 (0,12),  P2=2 (0,24)
        //   P3=5 (12,0), P4=6 (12,12), P5=7 (12,24)
        //   P6=10(24,0), P7=11(24,12), P8=12(24,24)
        // Puentes (no se solapan entre sí):
        //   B0=3 (6,6),  B1=4 (6,18)
        //   B2=8 (18,6), B3=9 (18,18)
        while true {
            var sol = [Int](repeating: 0, count: layout.uniqueCellCount)

            // 1) Centro P4 (12,12)
            let p4 = SudokuSolver.randomSolution()
            writeSubgrid(p4, to: &sol, ids: layout.subgridCellIDs[6])

            // 2) Puente B0 (6,6): fija esquina inferior-derecha desde P4.
            guard let b0 = solveSubgrid(layout.subgridCellIDs[3].map { sol[$0] }) else { continue }
            writeSubgrid(b0, to: &sol, ids: layout.subgridCellIDs[3])

            // 3) Puente B1 (6,18): evita en su caja superior-izquierda (r=0..2, c=0..2)
            //    los dígitos de las mismas filas globales (6..8) en B0's caja superior-derecha (r=0..2, c=6..8).
            var b1Forbidden = [Int](repeating: 0, count: 81)
            for lr in 0..<3 {
                var rowBits = 0
                for lc in 6..<9 {
                    rowBits |= 1 << b0[lr * 9 + lc]
                }
                for lc in 0..<3 {
                    b1Forbidden[lr * 9 + lc] |= rowBits
                }
            }
            guard let b1 = solveSubgrid(layout.subgridCellIDs[4].map { sol[$0] }, cellForbidden: b1Forbidden) else { continue }
            writeSubgrid(b1, to: &sol, ids: layout.subgridCellIDs[4])

            // 4) Puente B2 (18,6): evita en su caja superior-izquierda (r=0..2, c=0..2)
            //    los dígitos de las mismas columnas globales (6..8) en B0's caja inferior-izquierda (r=6..8, c=0..2).
            var b2Forbidden = [Int](repeating: 0, count: 81)
            for lc in 0..<3 {
                var colBits = 0
                for lr in 6..<9 {
                    colBits |= 1 << b0[lr * 9 + lc]
                }
                for lr in 0..<3 {
                    b2Forbidden[lr * 9 + lc] |= colBits
                }
            }
            guard let b2 = solveSubgrid(layout.subgridCellIDs[8].map { sol[$0] }, cellForbidden: b2Forbidden) else { continue }
            writeSubgrid(b2, to: &sol, ids: layout.subgridCellIDs[8])

            // 5) Puente B3 (18,18):
            //    - caja superior-derecha (r=0..2, c=6..8) evita cols globales 24..26 de B1 (r=6..8, c=6..8)
            //    - caja inferior-izquierda (r=6..8, c=0..2) evita filas globales 24..26 de B2 (r=6..8, c=6..8)
            var b3Forbidden = [Int](repeating: 0, count: 81)
            for lc in 6..<9 {
                var colBits = 0
                for lr in 6..<9 {
                    colBits |= 1 << b1[lr * 9 + lc]
                }
                for lr in 0..<3 {
                    b3Forbidden[lr * 9 + lc] |= colBits
                }
            }
            for lr in 6..<9 {
                var rowBits = 0
                for lc in 6..<9 {
                    rowBits |= 1 << b2[lr * 9 + lc]
                }
                for lc in 0..<3 {
                    b3Forbidden[lr * 9 + lc] |= rowBits
                }
            }
            guard let b3 = solveSubgrid(layout.subgridCellIDs[9].map { sol[$0] }, cellForbidden: b3Forbidden) else { continue }
            writeSubgrid(b3, to: &sol, ids: layout.subgridCellIDs[9])

            // 6) Los 8 primarios restantes ya son 100% compatibles con sus 1 o 2 cajas fijas.
            let remaining = [0, 1, 2, 5, 7, 10, 11, 12]
            var allOK = true
            for gridIdx in remaining {
                let ids = layout.subgridCellIDs[gridIdx]
                guard let solved = solveSubgrid(ids.map { sol[$0] }) else {
                    allOK = false
                    break
                }
                writeSubgrid(solved, to: &sol, ids: ids)
            }

            if allOK && isValidSolution(sol, layout: layout) {
                return sol
            }
        }
    }

    private static func writeSubgrid(_ values: [Int], to target: inout [Int], ids: [Int]) {
        for i in 0..<81 {
            target[ids[i]] = values[i]
        }
    }

    /// Resuelve un subtablero 9×9 con restricciones opcionales por casilla y orden aleatorio de dígitos.
    private static func solveSubgrid(_ initial: [Int], cellForbidden: [Int]? = nil) -> [Int]? {
        var cells = [Int](repeating: 0, count: 81)
        var rowMask = [Int](repeating: 0, count: 9)
        var colMask = [Int](repeating: 0, count: 9)
        var boxMask = [Int](repeating: 0, count: 9)

        for i in 0..<81 where initial[i] != 0 {
            let d = initial[i]
            let bit = 1 << d
            if let forbidden = cellForbidden, (forbidden[i] & bit) != 0 { return nil }
            let r = i / 9
            let c = i % 9
            let b = SudokuGeometry.box(i)
            if (rowMask[r] | colMask[c] | boxMask[b]) & bit != 0 { return nil }
            cells[i] = d
            rowMask[r] |= bit
            colMask[c] |= bit
            boxMask[b] |= bit
        }

        var nodes = 0
        func search() -> Bool {
            nodes += 1
            if nodes > 80_000 { return false }

            var bestIdx = -1
            var bestMask = 0
            var bestCount = 10

            for i in 0..<81 where cells[i] == 0 {
                let r = i / 9
                let c = i % 9
                let b = SudokuGeometry.box(i)
                let forbidden = cellForbidden?[i] ?? 0
                let avail = ~(rowMask[r] | colMask[c] | boxMask[b] | forbidden) & allDigits
                let count = avail.nonzeroBitCount
                if count == 0 { return false }
                if count < bestCount {
                    bestCount = count
                    bestIdx = i
                    bestMask = avail
                    if count == 1 { break }
                }
            }

            if bestIdx == -1 { return true }

            var digits = [Int]()
            digits.reserveCapacity(bestCount)
            var mask = bestMask
            while mask != 0 {
                digits.append(mask.trailingZeroBitCount)
                mask &= mask - 1
            }
            digits.shuffle()

            let r = bestIdx / 9
            let c = bestIdx % 9
            let b = SudokuGeometry.box(bestIdx)
            for d in digits {
                let bit = 1 << d
                cells[bestIdx] = d
                rowMask[r] |= bit
                colMask[c] |= bit
                boxMask[b] |= bit
                if search() { return true }
                cells[bestIdx] = 0
                rowMask[r] &= ~bit
                colMask[c] &= ~bit
                boxMask[b] &= ~bit
            }
            return false
        }

        return search() ? cells : nil
    }

    // MARK: Verificación de unicidad en grafo Multi-Sudoku

    private static func checkUniqueness(
        of grid: [Int],
        removedCell: Int,
        removedDigit: Int,
        layout: MultiSudokuLayout,
        maxNodes: Int
    ) -> Bool {
        // 1) Comprobación instantánea Naked Single en el grafo de peers compartidos.
        var used = 0
        for peer in layout.peers[removedCell] where grid[peer] != 0 {
            used |= 1 << grid[peer]
        }
        let avail = ~used & allDigits
        if avail == (1 << removedDigit) {
            return true
        }

        // 2) Propagación (Naked + Hidden Singles en todos los subtableros) + MRV acotado.
        var cells = grid
        var cand = [Int](repeating: allDigits, count: layout.uniqueCellCount)

        for i in 0..<layout.uniqueCellCount where cells[i] != 0 {
            let bit = 1 << cells[i]
            cand[i] = 0
            for peer in layout.peers[i] {
                cand[peer] &= ~bit
            }
        }

        func assign(_ i: Int, _ d: Int) -> Bool {
            let bit = 1 << d
            guard (cand[i] & bit) != 0 else { return false }
            cells[i] = d
            cand[i] = 0
            for peer in layout.peers[i] where cells[peer] == 0 {
                cand[peer] &= ~bit
                if cand[peer] == 0 { return false }
            }
            return true
        }

        var changed = true
        while changed {
            changed = false
            // Naked singles
            for i in 0..<layout.uniqueCellCount where cells[i] == 0 {
                let m = cand[i]
                if m == 0 { return false }
                if (m & (m - 1)) == 0 {
                    if !assign(i, m.trailingZeroBitCount) { return false }
                    changed = true
                }
            }
            if changed { continue }

            // Hidden singles
            for unit in layout.units {
                var placedMask = 0
                for idx in unit where cells[idx] != 0 {
                    placedMask |= 1 << cells[idx]
                }
                var missing = ~placedMask & allDigits
                while missing != 0 {
                    let d = missing.trailingZeroBitCount
                    missing &= missing - 1
                    let bit = 1 << d
                    var count = 0
                    var pos = -1
                    for idx in unit where cells[idx] == 0 && (cand[idx] & bit != 0) {
                        count += 1
                        pos = idx
                        if count > 1 { break }
                    }
                    if count == 0 { return false }
                    if count == 1 {
                        if !assign(pos, d) { return false }
                        changed = true
                    }
                }
            }
        }

        // Si ya quedó completamente resuelto solo por propagación, la solución es única.
        if !cells.contains(0) {
            return true
        }

        // Backtracking MRV acotado si aún quedan casillas.
        var solutions = 0
        var nodes = 0
        var aborted = false

        func search() {
            if aborted || solutions >= 2 { return }
            nodes += 1
            if nodes > maxNodes {
                aborted = true
                return
            }

            var bestIdx = -1
            var bestMask = 0
            var bestCount = 10

            for i in 0..<layout.uniqueCellCount where cells[i] == 0 {
                var usedBits = 0
                for peer in layout.peers[i] where cells[peer] != 0 {
                    usedBits |= 1 << cells[peer]
                }
                let availBits = ~usedBits & allDigits
                let c = availBits.nonzeroBitCount
                if c == 0 { return }
                if c < bestCount {
                    bestCount = c
                    bestIdx = i
                    bestMask = availBits
                    if c == 1 { break }
                }
            }

            if bestIdx == -1 {
                solutions += 1
                return
            }

            var mask = bestMask
            while mask != 0 {
                let d = mask.trailingZeroBitCount
                mask &= mask - 1
                cells[bestIdx] = d
                search()
                cells[bestIdx] = 0
                if aborted || solutions >= 2 { return }
            }
        }

        search()
        return !aborted && solutions == 1
    }
}

// MARK: - Caché y pregeneración en segundo plano

actor MultiPuzzleCache {
    static let shared = MultiPuzzleCache()

    private struct Key: Hashable {
        let variant: MultiVariant
        let difficulty: MultiDifficulty
    }

    private var cached: [Key: [MultiPuzzle]] = [:]
    private var inFlight: Set<Key> = []

    func nextPuzzle(variant: MultiVariant, difficulty: MultiDifficulty) async -> MultiPuzzle {
        let key = Key(variant: variant, difficulty: difficulty)
        if var list = cached[key], !list.isEmpty {
            let puzzle = list.removeFirst()
            cached[key] = list
            prewarm(variant: variant, difficulty: difficulty)
            return puzzle
        }

        let generated = await Task.detached(priority: .userInitiated) {
            MultiSudokuGenerator.generate(variant: variant, difficulty: difficulty)
        }.value

        prewarm(variant: variant, difficulty: difficulty)
        return generated
    }

    func prewarm(variant: MultiVariant, difficulty: MultiDifficulty) {
        let key = Key(variant: variant, difficulty: difficulty)
        guard (cached[key]?.count ?? 0) < 1, !inFlight.contains(key) else { return }
        inFlight.insert(key)

        Task.detached(priority: .utility) {
            let puzzle = MultiSudokuGenerator.generate(variant: variant, difficulty: difficulty)
            await self.store(puzzle, for: key)
        }
    }

    private func store(_ puzzle: MultiPuzzle, for key: Key) {
        inFlight.remove(key)
        var list = cached[key] ?? []
        if list.count < 2 {
            list.append(puzzle)
            cached[key] = list
        }
    }
}
