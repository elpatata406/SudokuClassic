import SwiftUI

/// Los 8 niveles de dificultad (7 estándar + 1 secreto desbloqueable).
///
/// La dificultad se controla con cuatro parámetros:
///  1. cuántas pistas quedan en el tablero (`clueRange`),
///  2. qué técnica lógica es la MÁS difícil que hace falta para resolverlo (`minTechnique`…`maxTechnique`),
///  3. si hace falta "adivinar"/encadenar (`guessing`) y cuántas bifurcaciones exige (`minGuesses`),
///  4. todo tablero garantiza solución única (`countSolutions == 1`).
enum Difficulty: Int, CaseIterable, Identifiable {
    case superEasy
    case easy
    case medium
    case hard
    case superHard
    case ultraHard
    case impossible
    case megaImpossible

    var id: Int { rawValue }

    /// 1...8
    var level: Int { rawValue + 1 }

    var isSecret: Bool { self == .megaImpossible }

    static var publicCases: [Difficulty] {
        allCases.filter { !$0.isSecret }
    }

    // MARK: - Presentación

    var title: String {
        switch self {
        case .superEasy: return "Súper Fácil"
        case .easy: return "Fácil"
        case .medium: return "Medio"
        case .hard: return "Difícil"
        case .superHard: return "Súper Difícil"
        case .ultraHard: return "Ultra Difícil"
        case .impossible: return "Imposible"
        case .megaImpossible: return "Mega Imposible"
        }
    }

    var subtitle: String {
        switch self {
        case .superEasy: return "Muchas pistas · para entrar en calor"
        case .easy: return "Lógica básica y números ocultos"
        case .medium: return "Bloques, filas y candidatos"
        case .hard: return "Pocas pistas y pares ocultos"
        case .superHard: return "Tríos, X-Wing y deducción fina"
        case .ultraHard: return "XY-Wing, Swordfish y mucha paciencia"
        case .impossible: return "Solo para maestros del sudoku"
        case .megaImpossible: return "Nivel secreto · pesadilla de solución única"
        }
    }

    var tint: Color {
        switch self {
        case .superEasy: return Color(hex: 0x34C759)
        case .easy: return Color(hex: 0x2CC9A0)
        case .medium: return Color(hex: 0xFFB020)
        case .hard: return Color(hex: 0xFF7A1A)
        case .superHard: return Color(hex: 0xFF3B30)
        case .ultraHard: return Color(hex: 0xC2185B)
        case .impossible: return Color(hex: 0x7B2FF7)
        case .megaImpossible: return Color.adaptive(light: 0x1E1F2B, dark: 0xF2C94C)
        }
    }

    // MARK: - Reglas de juego

    /// Ayuda visual de candidatos: solo en los 4 primeros niveles.
    var showsCandidateHints: Bool {
        rawValue <= Difficulty.hard.rawValue
    }

    /// Tiempo límite (en segundos) del modo Contrarreloj. Ajústalo a tu gusto.
    var timeLimit: Int {
        switch self {
        case .superEasy: return 4 * 60
        case .easy: return 6 * 60
        case .medium: return 9 * 60
        case .hard: return 13 * 60
        case .superHard: return 17 * 60
        case .ultraHard: return 22 * 60
        case .impossible: return 28 * 60
        case .megaImpossible: return 35 * 60
        }
    }

    // MARK: - Parámetros del generador

    /// Pistas finales. El generador "cava" hasta `lowerBound`; se acepta si quedan `<= upperBound`.
    var clueRange: ClosedRange<Int> {
        switch self {
        case .superEasy: return 39...42
        case .easy: return 34...37
        case .medium: return 29...32
        case .hard: return 25...28
        case .superHard: return 22...25
        case .ultraHard: return 19...23
        case .impossible: return 17...22
        case .megaImpossible: return 17...20
        }
    }

    /// Técnica más difícil que debe hacer falta, como mínimo.
    var minTechnique: Technique {
        switch self {
        case .superEasy: return .nakedSingle
        case .easy: return .hiddenSingle
        case .medium: return .lockedCandidates
        case .hard: return .nakedPair
        case .superHard: return .hiddenPair
        case .ultraHard: return .xWing
        case .impossible, .megaImpossible: return .guessing
        }
    }

    /// Técnica más difícil permitida, como máximo.
    var maxTechnique: Technique {
        switch self {
        case .superEasy, .easy: return .hiddenSingle
        case .medium: return .lockedCandidates
        case .hard: return .hiddenPair
        case .superHard: return .xWing
        case .ultraHard: return .swordfish
        case .impossible, .megaImpossible: return .guessing
        }
    }

    /// Bifurcaciones mínimas en el solver MRV para asegurar tableros realmente duros.
    var minGuesses: Int {
        switch self {
        case .impossible: return 3
        case .megaImpossible: return 10
        default: return 0
        }
    }

    /// Tiempo máximo (s) que el generador busca un tablero que cumpla los requisitos exactos.
    /// Pasado ese tiempo devuelve el candidato más parecido (siempre válido y de solución única).
    var generationBudget: TimeInterval {
        switch self {
        case .superEasy, .easy: return 2
        case .medium, .hard: return 3.5
        case .superHard: return 6
        case .ultraHard: return 8
        case .impossible: return 8
        case .megaImpossible: return 10
        }
    }

    /// 0 = cumple todos los requisitos; mayor = más lejos.
    func distance(clues: Int, technique: Technique, guesses: Int = 0) -> Int {
        var result = 0
        if technique < minTechnique {
            result += (minTechnique.rawValue - technique.rawValue) * 14
        }
        if technique > maxTechnique {
            result += (technique.rawValue - maxTechnique.rawValue) * 14
        }
        if clues > clueRange.upperBound {
            result += (clues - clueRange.upperBound) * 2
        }
        if guesses < minGuesses {
            result += (minGuesses - guesses) * 3
        }
        return result
    }
}
