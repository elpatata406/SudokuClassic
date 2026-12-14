import Foundation

/// Una casilla del tablero.
struct SudokuCell: Equatable, Codable {
    /// 0 = vacía, 1...9 = número colocado.
    var value: Int = 0
    /// Anotaciones (lápiz) como máscara de bits: el bit `d` indica que el número `d` está anotado.
    var notes: Int = 0
    /// `true` si es una pista inicial del puzzle (no editable).
    var isGiven: Bool = false

    func hasNote(_ digit: Int) -> Bool {
        notes & (1 << digit) != 0
    }
}
