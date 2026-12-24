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

    /// Vidas/fallos por defecto para los 4 primeros niveles.
    static let defaultMaxMistakes = 3

    var subtitle: String {
        switch self {
        case .superEasy: return "Escaneo limpio y ritmo ágil"
        case .easy: return "Singles ocultos y primeros bloqueos"
        case .medium: return "Bloqueos, pares y candidatos"
        case .hard: return "Pocas pistas, pares y tríos"
        case .superHard: return "Tríos, X-Wing, Skyscraper y 2 vidas"
        case .ultraHard: return "W-Wing, XY-Wing, Swordfish y 1 vida"
        case .impossible: return "Experto extremo · lógica dura y 1 vida"
        case .megaImpossible: return "Pesadilla máxima · 20 min y 1 vida"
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

    /// Vidas (límite de fallos) exacto por nivel:
    /// - Súper Fácil, Fácil, Medio y Difícil: mantienen su configuración actual (3).
    /// - Súper Difícil: exactamente 2 vidas.
    /// - Ultra Difícil, Imposible y Mega Imposible: exactamente 1 vida.
    var maxMistakes: Int {
        switch self {
        case .superEasy, .easy, .medium, .hard:
            return Self.defaultMaxMistakes
        case .superHard:
            return 2
        case .ultraHard, .impossible, .megaImpossible:
            return 1
        }
    }

    /// A partir de Súper Difícil el límite de vidas es obligatorio (no se puede desactivar).
    var enforcesMistakeLimit: Bool {
        rawValue >= Difficulty.superHard.rawValue
    }

    /// Tiempo límite (en segundos) del modo Contrarreloj.
    /// Exigentes pero resolubles con lógica limpia; el último nivel dura exactamente 20 min (1200 s).
    var timeLimit: Int {
        switch self {
        case .superEasy: return 3 * 60          // 180 s
        case .easy: return 4 * 60               // 240 s
        case .medium: return 6 * 60             // 360 s
        case .hard: return 9 * 60               // 540 s
        case .superHard: return 12 * 60         // 720 s
        case .ultraHard: return 14 * 60         // 840 s
        case .impossible: return 17 * 60        // 1020 s
        case .megaImpossible: return 20 * 60    // 1200 s exactos
        }
    }

    // MARK: - Parámetros del generador

    /// Pistas finales inspiradas en curvas clásicas de webs/libros (NYT, SudokuWiki, Hodoku, Nikoli).
    /// El generador "cava" hasta `lowerBound`; se acepta si quedan `<= upperBound`.
    var clueRange: ClosedRange<Int> {
        switch self {
        case .superEasy: return 36...39
        case .easy: return 32...35
        case .medium: return 28...31
        case .hard: return 24...27
        case .superHard: return 22...25
        case .ultraHard: return 20...23
        case .impossible: return 18...21
        case .megaImpossible: return 17...19
        }
    }

    /// Técnica más difícil que debe hacer falta, como mínimo.
    var minTechnique: Technique {
        switch self {
        case .superEasy: return .hiddenSingle
        case .easy: return .hiddenSingle
        case .medium: return .lockedCandidates
        case .hard: return .nakedPair
        case .superHard: return .nakedTriple
        case .ultraHard: return .xWing
        case .impossible: return .xyzWing
        case .megaImpossible: return .guessing
        }
    }

    /// Técnica más difícil permitida, como máximo.
    var maxTechnique: Technique {
        switch self {
        case .superEasy: return .hiddenSingle
        case .easy: return .lockedCandidates
        case .medium: return .hiddenPair
        case .hard: return .hiddenTriple
        case .superHard: return .wWing
        case .ultraHard, .impossible, .megaImpossible: return .guessing
        }
    }

    /// Puntuación lógica acumulada mínima para evitar tableros "planos" con una sola técnica fácil.
    var minLogicScore: Int {
        switch self {
        case .superEasy: return 6
        case .easy: return 15
        case .medium: return 30
        case .hard: return 52
        case .superHard: return 75
        case .ultraHard: return 130
        case .impossible: return 210
        case .megaImpossible: return 280
        }
    }

    /// Pasos mínimos de eliminación lógica (no singles) cuando el tablero se resuelve por lógica pura.
    var minNonSingleSteps: Int {
        switch self {
        case .superEasy, .easy: return 0
        case .medium: return 1
        case .hard: return 2
        case .superHard: return 3
        case .ultraHard: return 4
        case .impossible, .megaImpossible: return 4
        }
    }

    /// Callejones sin salida mínimos en el solver MRV cuando el tablero supera la lógica humana implementada.
    var minBacktracks: Int {
        switch self {
        case .ultraHard: return 4
        case .impossible: return 24
        case .megaImpossible: return 60
        default: return 0
        }
    }

    /// Casillas vacías mínimas cuando el solver lógico se atasca (niveles extremos).
    var minStalledEmpties: Int {
        switch self {
        case .impossible: return 28
        case .megaImpossible: return 38
        default: return 0
        }
    }

    /// Tiempo máximo (s) que el generador busca un tablero que cumpla los requisitos exactos.
    /// Pasado ese tiempo devuelve el candidato más parecido (siempre válido y de solución única).
    var generationBudget: TimeInterval {
        switch self {
        case .superEasy: return 2.0
        case .easy: return 2.5
        case .medium: return 3.5
        case .hard: return 5.0
        case .superHard: return 6.5
        case .ultraHard: return 8.5
        case .impossible: return 10.5
        case .megaImpossible: return 13.0
        }
    }

    /// 0 = cumple todos los requisitos; mayor = más lejos.
    func distance(
        clues: Int,
        grade: LogicGrade,
        backtracks: Int = 0
    ) -> Int {
        var result = 0
        if grade.hardest < minTechnique {
            result += (minTechnique.rawValue - grade.hardest.rawValue) * 18
        }
        if grade.hardest > maxTechnique {
            result += (grade.hardest.rawValue - maxTechnique.rawValue) * 18
        }
        if clues > clueRange.upperBound {
            result += (clues - clueRange.upperBound) * 4
        }
        if grade.score < minLogicScore {
            result += (minLogicScore - grade.score) / 2
        }
        if grade.solvedByLogic && grade.nonSingleSteps < minNonSingleSteps {
            result += (minNonSingleSteps - grade.nonSingleSteps) * 10
        }
        if grade.hardest == .guessing && backtracks < minBacktracks {
            result += (minBacktracks - backtracks) * 2
        }
        if grade.hardest == .guessing && grade.stalledEmpties < minStalledEmpties {
            result += (minStalledEmpties - grade.stalledEmpties) * 2
        }
        return result
    }

    /// Sobrecarga de compatibilidad.
    func distance(clues: Int, technique: Technique, backtracks: Int = 0) -> Int {
        distance(
            clues: clues,
            grade: LogicGrade(
                hardest: technique,
                score: minLogicScore,
                nonSingleSteps: minNonSingleSteps,
                stalledEmpties: technique == .guessing ? minStalledEmpties : 0
            ),
            backtracks: backtracks
        )
    }
}
