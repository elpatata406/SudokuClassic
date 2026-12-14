import Foundation

enum GameMode: Int, CaseIterable, Identifiable {
    case relaxed
    case timed

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .relaxed: return "Relajado"
        case .timed: return "Contrarreloj"
        }
    }

    var icon: String {
        switch self {
        case .relaxed: return "leaf.fill"
        case .timed: return "timer"
        }
    }
}
