import Foundation

// MARK: - Modelo 25×25

enum GiantDifficulty: Int, CaseIterable, Identifiable, Codable {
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

    var subtitle: String {
        switch self {
        case .easy: return "Más pistas · escaneo fluido de bloques 5×5"
        case .medium: return "Equilibrado · requiere candidatos y cruces"
        case .hard: return "Muy exigente · pocas pistas y lógica real"
        }
    }

    /// Pistas objetivo sobre 625 casillas (25×25).
    var targetClues: Int {
        switch self {
        case .easy: return 375
        case .medium: return 330
        case .hard: return 285
        }
    }

    /// Presupuesto máximo (segundos) de excavación manteniendo unicidad probada.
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

struct GiantCell: Equatable, Codable {
    /// 0 = vacía, 1...25 = número colocado.
    var value: Int = 0
    /// Notas como máscara de bits (`1 << digit` para 1...25).
    var notes: UInt32 = 0
    var isGiven: Bool = false

    func hasNote(_ digit: Int) -> Bool {
        guard (1...25).contains(digit) else { return false }
        return (notes & (UInt32(1) << digit)) != 0
    }
}

struct GiantPuzzle: Codable, Equatable {
    let difficulty: GiantDifficulty
    let puzzle: [Int]      // 625 valores (0 = vacía, 1...25 = pista)
    let solution: [Int]    // 625 valores (1...25)

    var clues: Int {
        puzzle.reduce(0) { $0 + ($1 == 0 ? 0 : 1) }
    }
}

// MARK: - Geometría 25×25

enum GiantGeometry {
    static let size = 25
    static let boxSize = 5
    static let cellCount = 625

    static func row(_ index: Int) -> Int { index / size }
    static func col(_ index: Int) -> Int { index % size }
    static func box(_ index: Int) -> Int {
        (row(index) / boxSize) * boxSize + (col(index) / boxSize)
    }

    /// 75 unidades de 25 casillas: [0...24] filas, [25...49] columnas, [50...74] bloques 5×5.
    static let units: [[Int]] = {
        var result = [[Int]]()
        result.reserveCapacity(75)
        for r in 0..<size {
            result.append((0..<size).map { r * size + $0 })
        }
        for c in 0..<size {
            result.append((0..<size).map { $0 * size + c })
        }
        for b in 0..<size {
            let sr = (b / boxSize) * boxSize
            let sc = (b % boxSize) * boxSize
            var members = [Int]()
            members.reserveCapacity(size)
            for dr in 0..<boxSize {
                for dc in 0..<boxSize {
                    members.append((sr + dr) * size + (sc + dc))
                }
            }
            result.append(members)
        }
        return result
    }()

    /// Las 64 casillas compañeras (fila, columna o bloque 5×5) para cada casilla.
    static let peers: [[Int]] = (0..<cellCount).map { i in
        let r = row(i)
        let c = col(i)
        let b = box(i)
        var set = Set<Int>()
        set.reserveCapacity(64)
        for x in 0..<size {
            set.insert(r * size + x)
            set.insert(x * size + c)
        }
        let sr = (b / boxSize) * boxSize
        let sc = (b % boxSize) * boxSize
        for dr in 0..<boxSize {
            for dc in 0..<boxSize {
                set.insert((sr + dr) * size + (sc + dc))
            }
        }
        set.remove(i)
        return Array(set)
    }
}

// MARK: - Solucionador y verificador 25×25 (UInt32 bitmasks)

enum GiantUniqueness {
    case unique
    case multiple
    case invalid
    case budgetExceeded
}

enum GiantSolver {
    /// Bits 1...25 activados.
    static let allDigits: UInt32 = (UInt32(1) << 26) - 2

    /// Valida matemáticamente que un tablero 25×25 resuelto cumpla todas las reglas.
    static func isValidSolution(_ grid: [Int]) -> Bool {
        guard grid.count == GiantGeometry.cellCount else { return false }
        var rowMask = [UInt32](repeating: 0, count: 25)
        var colMask = [UInt32](repeating: 0, count: 25)
        var boxMask = [UInt32](repeating: 0, count: 25)

        for i in 0..<GiantGeometry.cellCount {
            let d = grid[i]
            guard (1...25).contains(d) else { return false }
            let bit = UInt32(1) << d
            let r = i / 25
            let c = i % 25
            let b = GiantGeometry.box(i)
            if (rowMask[r] | colMask[c] | boxMask[b]) & bit != 0 { return false }
            rowMask[r] |= bit
            colMask[c] |= bit
            boxMask[b] |= bit
        }
        return true
    }

    /// Comprueba si quitar la pista en `index` mantiene unicidad de forma instantánea
    /// (por Naked Single o Hidden Single en su fila, columna o bloque) o vía solver acotado.
    static func checkUniqueness(
        of grid: [Int],
        rowMask: [UInt32],
        colMask: [UInt32],
        boxMask: [UInt32],
        removedIndex: Int,
        removedDigit: Int,
        maxNodes: Int = 1800
    ) -> GiantUniqueness {
        let r = removedIndex / 25
        let c = removedIndex % 25
        let b = GiantGeometry.box(removedIndex)
        let bit = UInt32(1) << removedDigit

        // 1) Ruta rápida O(1): Naked Single inmediato en la casilla vaciada.
        let available = ~(rowMask[r] | colMask[c] | boxMask[b]) & allDigits
        if available == bit {
            return .unique
        }

        // 2) Ruta rápida O(25): Hidden Single inmediato en fila, columna o bloque.
        var canGoElsewhereInRow = false
        for cc in 0..<25 where cc != c {
            let idx = r * 25 + cc
            if grid[idx] == 0 {
                let bb = GiantGeometry.box(idx)
                if ((rowMask[r] | colMask[cc] | boxMask[bb]) & bit) == 0 {
                    canGoElsewhereInRow = true
                    break
                }
            }
        }
        if !canGoElsewhereInRow { return .unique }

        var canGoElsewhereInCol = false
        for rr in 0..<25 where rr != r {
            let idx = rr * 25 + c
            if grid[idx] == 0 {
                let bb = GiantGeometry.box(idx)
                if ((rowMask[rr] | colMask[c] | boxMask[bb]) & bit) == 0 {
                    canGoElsewhereInCol = true
                    break
                }
            }
        }
        if !canGoElsewhereInCol { return .unique }

        var canGoElsewhereInBox = false
        let sr = (b / 5) * 5
        let sc = (b % 5) * 5
        outer: for dr in 0..<5 {
            for dc in 0..<5 {
                let idx = (sr + dr) * 25 + (sc + dc)
                if idx == removedIndex || grid[idx] != 0 { continue }
                let rr = sr + dr
                let cc = sc + dc
                if ((rowMask[rr] | colMask[cc] | boxMask[b]) & bit) == 0 {
                    canGoElsewhereInBox = true
                    break outer
                }
            }
        }
        if !canGoElsewhereInBox { return .unique }

        // 3) Propagación (Naked + Hidden Singles) + backtracking MRV acotado.
        var search = BoundedBacktracker(
            grid: grid,
            rowMask: rowMask,
            colMask: colMask,
            boxMask: boxMask,
            maxNodes: maxNodes
        )
        return search.proveUniqueness()
    }

    static func isValidUniquePuzzle(_ puzzle: [Int], solution: [Int]) -> Bool {
        guard puzzle.count == GiantGeometry.cellCount, isValidSolution(solution) else { return false }
        for i in 0..<GiantGeometry.cellCount where puzzle[i] != 0 && puzzle[i] != solution[i] {
            return false
        }
        return true
    }

    /// Genera una solución 25×25 completamente válida y aleatoria en < 1 ms mediante
    /// fórmula base cíclica + permutaciones isomórficas (dígitos, bandas, filas, pilas, columnas y transposición).
    static func randomSolution() -> [Int] {
        var digits = Array(1...25)
        digits.shuffle()

        var bandOrder = Array(0..<5)
        bandOrder.shuffle()
        var rows = [Int]()
        rows.reserveCapacity(25)
        for band in bandOrder {
            var inner = Array(0..<5)
            inner.shuffle()
            for r in inner {
                rows.append(band * 5 + r)
            }
        }

        var stackOrder = Array(0..<5)
        stackOrder.shuffle()
        var cols = [Int]()
        cols.reserveCapacity(25)
        for stack in stackOrder {
            var inner = Array(0..<5)
            inner.shuffle()
            for c in inner {
                cols.append(stack * 5 + c)
            }
        }

        let transpose = Bool.random()
        var grid = [Int](repeating: 0, count: GiantGeometry.cellCount)
        for r in 0..<25 {
            for c in 0..<25 {
                let rr = transpose ? cols[c] : rows[r]
                let cc = transpose ? rows[r] : cols[c]
                let baseValue = (rr * 5 + rr / 5 + cc) % 25
                grid[r * 25 + c] = digits[baseValue]
            }
        }
        return grid
    }
}

private struct BoundedBacktracker {
    private var cells: [Int]
    private var rowMask: [UInt32]
    private var colMask: [UInt32]
    private var boxMask: [UInt32]
    private var solutions = 0
    private var nodes = 0
    private let maxNodes: Int
    private var aborted = false

    init(grid: [Int], rowMask: [UInt32], colMask: [UInt32], boxMask: [UInt32], maxNodes: Int) {
        self.cells = grid
        self.rowMask = rowMask
        self.colMask = colMask
        self.boxMask = boxMask
        self.maxNodes = maxNodes
    }

    mutating func proveUniqueness() -> GiantUniqueness {
        if !propagateSingles() {
            return .invalid
        }
        search()
        if aborted { return .budgetExceeded }
        if solutions == 1 { return .unique }
        if solutions >= 2 { return .multiple }
        return .invalid
    }

    private mutating func place(_ idx: Int, _ digit: Int) {
        let bit = UInt32(1) << digit
        cells[idx] = digit
        rowMask[idx / 25] |= bit
        colMask[idx % 25] |= bit
        boxMask[GiantGeometry.box(idx)] |= bit
    }

    private mutating func remove(_ idx: Int, _ digit: Int) {
        let bit = UInt32(1) << digit
        cells[idx] = 0
        rowMask[idx / 25] &= ~bit
        colMask[idx % 25] &= ~bit
        boxMask[GiantGeometry.box(idx)] &= ~bit
    }

    /// Aplica Naked Singles y Hidden Singles hasta punto fijo.
    /// Devuelve `false` si detecta una contradicción.
    private mutating func propagateSingles() -> Bool {
        var changed = true
        while changed {
            changed = false

            // Naked Singles
            for i in 0..<GiantGeometry.cellCount where cells[i] == 0 {
                let r = i / 25
                let c = i % 25
                let b = GiantGeometry.box(i)
                let avail = ~(rowMask[r] | colMask[c] | boxMask[b]) & GiantSolver.allDigits
                if avail == 0 { return false }
                if (avail & (avail - 1)) == 0 {
                    place(i, avail.trailingZeroBitCount)
                    changed = true
                }
            }

            if changed { continue }

            // Hidden Singles por unidad
            for unit in GiantGeometry.units {
                var unionUsed: UInt32 = 0
                for idx in unit where cells[idx] != 0 {
                    unionUsed |= UInt32(1) << cells[idx]
                }
                var missing = ~unionUsed & GiantSolver.allDigits
                while missing != 0 {
                    let digit = missing.trailingZeroBitCount
                    missing &= missing - 1
                    let bit = UInt32(1) << digit
                    var count = 0
                    var pos = -1
                    for idx in unit where cells[idx] == 0 {
                        let r = idx / 25
                        let c = idx % 25
                        let b = GiantGeometry.box(idx)
                        if ((rowMask[r] | colMask[c] | boxMask[b]) & bit) == 0 {
                            count += 1
                            pos = idx
                            if count > 1 { break }
                        }
                    }
                    if count == 0 { return false }
                    if count == 1 {
                        place(pos, digit)
                        changed = true
                    }
                }
            }
        }
        return true
    }

    private mutating func search() {
        if aborted || solutions >= 2 { return }
        nodes += 1
        if nodes > maxNodes {
            aborted = true
            return
        }

        var bestIndex = -1
        var bestMask: UInt32 = 0
        var bestCount = 26

        for i in 0..<GiantGeometry.cellCount where cells[i] == 0 {
            let r = i / 25
            let c = i % 25
            let b = GiantGeometry.box(i)
            let avail = ~(rowMask[r] | colMask[c] | boxMask[b]) & GiantSolver.allDigits
            let count = avail.nonzeroBitCount
            if count == 0 { return }
            if count < bestCount {
                bestCount = count
                bestIndex = i
                bestMask = avail
                if count == 1 { break }
            }
        }

        if bestIndex == -1 {
            solutions += 1
            return
        }

        var mask = bestMask
        while mask != 0 {
            let digit = mask.trailingZeroBitCount
            mask &= mask - 1
            place(bestIndex, digit)
            search()
            remove(bestIndex, digit)
            if aborted || solutions >= 2 { return }
        }
    }
}

// MARK: - Generador 25×25

enum GiantSudokuGenerator {
    static func generate(
        difficulty: GiantDifficulty,
        isCancelled: () -> Bool = { false }
    ) -> GiantPuzzle {
        let solution = GiantSolver.randomSolution()
        var puzzle = solution

        var rowMask = [UInt32](repeating: GiantSolver.allDigits, count: 25)
        var colMask = [UInt32](repeating: GiantSolver.allDigits, count: 25)
        var boxMask = [UInt32](repeating: GiantSolver.allDigits, count: 25)

        var clues = GiantGeometry.cellCount
        let target = difficulty.targetClues
        let deadline = Date().addingTimeInterval(difficulty.generationBudget)
        let maxNodes = difficulty == .hard ? 2200 : (difficulty == .medium ? 1600 : 1000)

        // Orden de excavación: en Difícil prioriza ligeramente vaciar bloques alternos y dígitos elegidos
        // para forzar búsqueda entre bloques 5×5 como en revistas de sudokus gigantes.
        let order: [Int]
        if difficulty == .hard {
            let starvedDigits = Set((1...25).shuffled().prefix(6))
            order = (0..<GiantGeometry.cellCount).shuffled().sorted { a, b in
                let wa = starvedDigits.contains(solution[a]) ? 1 : 0
                let wb = starvedDigits.contains(solution[b]) ? 1 : 0
                return wa > wb
            }
        } else {
            order = (0..<GiantGeometry.cellCount).shuffled()
        }

        for idx in order {
            if isCancelled() || clues <= target || Date() >= deadline { break }
            let digit = puzzle[idx]
            guard digit != 0 else { continue }

            let bit = UInt32(1) << digit
            let r = idx / 25
            let c = idx % 25
            let b = GiantGeometry.box(idx)

            puzzle[idx] = 0
            rowMask[r] &= ~bit
            colMask[c] &= ~bit
            boxMask[b] &= ~bit

            let check = GiantSolver.checkUniqueness(
                of: puzzle,
                rowMask: rowMask,
                colMask: colMask,
                boxMask: boxMask,
                removedIndex: idx,
                removedDigit: digit,
                maxNodes: maxNodes
            )

            if check == .unique {
                clues -= 1
            } else {
                // Restaura la pista si no queda garantizada la solución única dentro del presupuesto.
                puzzle[idx] = digit
                rowMask[r] |= bit
                colMask[c] |= bit
                boxMask[b] |= bit
            }
        }

        return GiantPuzzle(difficulty: difficulty, puzzle: puzzle, solution: solution)
    }
}

// MARK: - Caché y pregeneración en segundo plano

actor GiantPuzzleCache {
    static let shared = GiantPuzzleCache()

    private var cached: [GiantDifficulty: [GiantPuzzle]] = [:]
    private var inFlight: Set<GiantDifficulty> = []

    /// Obtiene un puzzle 25×25 cacheado al instante o lo genera en segundo plano.
    /// Además dispara la pregeneración del siguiente para evitar esperas en el iPhone.
    func nextPuzzle(for difficulty: GiantDifficulty) async -> GiantPuzzle {
        if var list = cached[difficulty], !list.isEmpty {
            let puzzle = list.removeFirst()
            cached[difficulty] = list
            prewarm(difficulty: difficulty)
            return puzzle
        }

        let generated = await Task.detached(priority: .userInitiated) {
            GiantSudokuGenerator.generate(difficulty: difficulty)
        }.value

        prewarm(difficulty: difficulty)
        return generated
    }

    func prewarm(difficulty: GiantDifficulty) {
        let count = cached[difficulty]?.count ?? 0
        guard count < 1, !inFlight.contains(difficulty) else { return }
        inFlight.insert(difficulty)

        Task.detached(priority: .utility) {
            let puzzle = GiantSudokuGenerator.generate(difficulty: difficulty)
            await self.store(puzzle, for: difficulty)
        }
    }

    private func store(_ puzzle: GiantPuzzle, for difficulty: GiantDifficulty) {
        inFlight.remove(difficulty)
        var list = cached[difficulty] ?? []
        if list.count < 2 {
            list.append(puzzle)
            cached[difficulty] = list
        }
    }

    func hasCached(for difficulty: GiantDifficulty) -> Bool {
        !(cached[difficulty]?.isEmpty ?? true)
    }
}
