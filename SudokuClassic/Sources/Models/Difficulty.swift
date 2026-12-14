import SwiftUI

/// Los 7 niveles de dificultad.
///
/// La dificultad se controla con tres parámetros:
///  1. cuántas pistas quedan en el tablero (`clueRange`),
///  2. qué técnica lógica es la MÁS difícil que hace falta para resolverlo (`minTechnique`…`maxTechnique`),
///  3. si hace falta "adivinar" (el nivel Imposible exige que las técnicas implementadas no basten).
enum Difficulty: Int, CaseIterable, Identifiable {
    case superEasy
    case easy
    case medium
    case hard
    case superHard
    case ultraHard
    case impossible

    var id: Int { rawValue }

    /// 1...7
    var level: Int { rawValue + 1 }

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
        }
    }

    var subtitle: String {
        switch self {
        case .superEasy: return "Muchas pistas · para entrar en calor"
        case .easy: return "Solo lógica básica"
        case .medium: return "Hay que buscar números ocultos"
        case .hard: return "Pocas pistas y técnicas de bloque"
        case .superHard: return "Obliga a eliminar candidatos"
        case .ultraHard: return "Pares, patrones y mucha paciencia"
        case .impossible: return "Solo para maestros del sudoku"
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
        case .ultraHard: return 21 * 60
        case .impossible: return 25 * 60
        }
    }

    // MARK: - Parámetros del generador

    /// Pistas finales. El generador "cava" hasta `lowerBound`; se acepta si quedan `<= upperBound`.
    var clueRange: ClosedRange<Int> {
        switch self {
        case .superEasy: return 44...46
        case .easy: return 38...40
        case .medium: return 32...34
        case .hard: return 28...31
        case .superHard: return 24...28
        case .ultraHard: return 22...26
        case .impossible: return 17...25
        }
    }

    /// Técnica más difícil que debe hacer falta, como mínimo.
    var minTechnique: Technique {
        switch self {
        case .superEasy, .easy: return .nakedSingle
        case .medium, .hard: return .hiddenSingle
        case .superHard: return .lockedCandidates
        case .ultraHard: return .nakedPair
        case .impossible: return .guessing
        }
    }

    /// Técnica más difícil permitida, como máximo.
    var maxTechnique: Technique {
        switch self {
        case .superEasy: return .nakedSingle
        case .easy, .medium: return .hiddenSingle
        case .hard: return .lockedCandidates
        case .superHard: return .nakedPair
        case .ultraHard: return .xWing
        case .impossible: return .guessing
        }
    }

    /// Tiempo máximo (s) que el generador busca un tablero que cumpla los requisitos exactos.
    /// Pasado ese tiempo devuelve el candidato más parecido (siempre válido y de solución única).
    var generationBudget: TimeInterval {
        switch self {
        case .superEasy, .easy: return 2
        case .medium, .hard: return 3
        case .superHard: return 6
        case .ultraHard, .impossible: return 8
        }
    }

    /// 0 = cumple todos los requisitos; mayor = más lejos.
    func distance(clues: Int, technique: Technique) -> Int {
        var result = 0
        if technique < minTechnique {
            result += (minTechnique.rawValue - technique.rawValue) * 10
        }
        if technique > maxTechnique {
            result += (technique.rawValue - maxTechnique.rawValue) * 10
        }
        if clues > clueRange.upperBound {
            result += clues - clueRange.upperBound
        }
        return result
    }
}
