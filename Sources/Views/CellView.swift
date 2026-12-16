import SwiftUI

/// Una casilla del tablero. Es una vista "tonta": recibe todo ya calculado.
struct CellView: View {
    let index: Int
    let cell: SudokuCell
    let size: CGFloat
    let isSelected: Bool
    let isRelated: Bool        // misma fila / columna / bloque que la casilla seleccionada
    let isSameDigit: Bool      // contiene el número activo
    let isCandidate: Bool      // casilla vacía donde el número activo es legal (ayuda)
    let isWrong: Bool
    let isDropTarget: Bool     // casilla válida resaltada al arrastrar un número encima
    let isDropBlocked: Bool    // casilla bloqueada (fija o ya correcta) bajo el arrastre
    let isDropGuide: Bool      // fila/columna de guía durante el arrastre
    let previewDigit: Int?     // número arrastrado para previsualización fantasma
    let previewIsNote: Bool
    let activeDigit: Int?

    private var isAlternatingBox: Bool {
        let box = SudokuGeometry.box(index)
        return ((box / 3) + (box % 3)) % 2 == 1
    }

    var body: some View {
        ZStack {
            Rectangle()
                .fill(backgroundColor)
                .animation(.easeOut(duration: 0.10), value: backgroundColor)

            if isDropTarget {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(
                        Theme.accent,
                        style: previewIsNote
                            ? StrokeStyle(lineWidth: 2, dash: [4, 2.5])
                            : StrokeStyle(lineWidth: 2.4)
                    )
                    .padding(2)
            } else if isDropBlocked {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(Color.secondary.opacity(0.45), lineWidth: 1.5)
                    .padding(2)
            }

            if isDropTarget, let preview = previewDigit, !previewIsNote, (cell.value == 0 || isWrong) {
                Text("\(preview)")
                    .font(.system(size: size * 0.57, weight: .bold, design: .rounded))
                    .foregroundColor(Theme.accent.opacity(0.45))
            } else if cell.value != 0 {
                Text("\(cell.value)")
                    .font(.system(size: size * 0.57, weight: cell.isGiven ? .bold : .semibold, design: .rounded))
                    .foregroundColor(textColor)
                    .transition(.scale(scale: 0.35).combined(with: .opacity))
            } else if cell.notes != 0 {
                notesGrid
            }
        }
        .animation(.spring(response: 0.28, dampingFraction: 0.65), value: cell.value)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    // MARK: Colores

    private var backgroundColor: Color {
        if isDropTarget { return Theme.accent.opacity(0.24) }
        if isSelected { return isWrong ? Theme.danger : Theme.accent }
        if isWrong { return Theme.danger.opacity(0.18) }
        if isSameDigit { return Theme.accent.opacity(0.22) }
        if isCandidate { return Theme.hintGreen.opacity(0.26) }
        if isDropGuide { return Theme.accent.opacity(0.10) }
        if isRelated { return Theme.accent.opacity(0.08) }
        return isAlternatingBox ? Theme.subgridTint : Color.clear
    }

    private var textColor: Color {
        if isSelected { return Color.white }
        if isWrong { return Theme.danger }
        if cell.isGiven { return Theme.givenInk }
        return Theme.accent
    }

    // MARK: Anotaciones 3x3

    private var notesGrid: some View {
        VStack(spacing: 0) {
            ForEach(0..<3, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { c in
                        noteText(digit: r * 3 + c + 1)
                    }
                }
            }
        }
        .padding(2)
    }

    private func noteText(digit: Int) -> some View {
        let isOn = cell.hasNote(digit)
        let highlighted = isOn && digit == activeDigit
        return Text(isOn ? "\(digit)" : " ")
            .font(.system(size: size * 0.23, weight: highlighted ? .heavy : .medium, design: .rounded))
            .foregroundColor(highlighted ? Theme.accent : Color.secondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var accessibilityText: String {
        let row = index / 9 + 1
        let col = index % 9 + 1
        let content = cell.value != 0 ? "valor \(cell.value)" : "vacía"
        return "Fila \(row), columna \(col), \(content)"
    }
}
