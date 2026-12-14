import SwiftUI

/// Teclado numérico inferior (1-9). Muestra cuántas unidades de cada número faltan.
struct NumberPadView: View {
    @EnvironmentObject private var game: GameViewModel

    var body: some View {
        HStack(spacing: 5) {
            ForEach(1...9, id: \.self) { digit in
                NumberKey(
                    digit: digit,
                    remaining: game.remainingCount(of: digit),
                    isActive: game.activeDigit == digit,
                    notesMode: game.notesMode
                ) {
                    game.inputDigit(digit)
                }
            }
        }
    }
}

private struct NumberKey: View {
    let digit: Int
    let remaining: Int
    let isActive: Bool
    let notesMode: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Text("\(digit)")
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                Text(remaining > 0 ? "\(remaining)" : " ")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .opacity(0.65)
            }
            .foregroundColor(isActive ? Color.white : Theme.accent)
            .frame(maxWidth: .infinity)
            .frame(height: 62)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isActive ? Theme.accent : Theme.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(
                        notesMode ? Theme.accent.opacity(0.55) : Color.clear,
                        style: StrokeStyle(lineWidth: 1.2, dash: [3, 3])
                    )
            )
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(remaining == 0)
        .opacity(remaining == 0 ? 0.35 : 1)
        .accessibilityLabel("Número \(digit), quedan \(remaining)")
    }
}
