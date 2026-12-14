import Foundation

/// Geometría del tablero. Las casillas se indexan de forma plana: 0...80 (fila * 9 + columna).
enum SudokuGeometry {
    static func row(_ index: Int) -> Int { index / 9 }
    static func col(_ index: Int) -> Int { index % 9 }
    static func box(_ index: Int) -> Int { (index / 27) * 3 + (index % 9) / 3 }

    /// Las 20 casillas que comparten fila, columna o bloque con cada casilla.
    static let peers: [[Int]] = (0..<81).map { i in
        (0..<81).filter { j in
            guard j != i else { return false }
            return SudokuGeometry.row(i) == SudokuGeometry.row(j)
                || SudokuGeometry.col(i) == SudokuGeometry.col(j)
                || SudokuGeometry.box(i) == SudokuGeometry.box(j)
        }
    }

    static let peerSets: [Set<Int>] = peers.map { Set($0) }

    /// 27 unidades de 9 casillas: [0...8] filas, [9...17] columnas, [18...26] bloques 3x3.
    static let units: [[Int]] = {
        var result = [[Int]]()
        for r in 0..<9 {
            result.append((0..<9).map { r * 9 + $0 })
        }
        for c in 0..<9 {
            result.append((0..<9).map { $0 * 9 + c })
        }
        for b in 0..<9 {
            let startRow = (b / 3) * 3
            let startCol = (b % 3) * 3
            var members = [Int]()
            for dr in 0..<3 {
                for dc in 0..<3 {
                    members.append((startRow + dr) * 9 + startCol + dc)
                }
            }
            result.append(members)
        }
        return result
    }()
}
