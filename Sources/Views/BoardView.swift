import SwiftUI

struct BoardFramePreferenceKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

struct BoardView: View {
    @EnvironmentObject private var game: GameViewModel
    var dropTargetIndex: Int? = nil
    var draggedDigit: Int? = nil

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let cellSize = side / 9
            let effectiveDigit = draggedDigit ?? game.activeDigit
            let candidates = game.candidateIndices(for: effectiveDigit)

            ZStack(alignment: .topLeading) {
                Theme.boardBackground

                if game.cells.count == 81 {
                    VStack(spacing: 0) {
                        ForEach(0..<9, id: \.self) { row in
                            HStack(spacing: 0) {
                                ForEach(0..<9, id: \.self) { col in
                                    let index = row * 9 + col
                                    cellView(index: index, size: cellSize, candidates: candidates)
                                        .frame(width: cellSize, height: cellSize)
                                        .contentShape(Rectangle())
                                        .onTapGesture { game.selectCell(index) }
                                }
                            }
                        }
                    }
                }

                // Líneas finas (casillas) y gruesas (bloques 3x3)
                GridLines(thick: false)
                    .stroke(Theme.gridThin, lineWidth: 0.7)
                    .allowsHitTesting(false)
                GridLines(thick: true)
                    .stroke(Theme.gridThick, lineWidth: 2)
                    .allowsHitTesting(false)
            }
            .frame(width: side, height: side)
            .background(
                GeometryReader { boardGeo in
                    Color.clear.preference(
                        key: BoardFramePreferenceKey.self,
                        value: boardGeo.frame(in: .named("GameSpace"))
                    )
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Theme.gridThick, lineWidth: 2.5)
                    .allowsHitTesting(false)
            )
            .shadow(color: Color.black.opacity(0.08), radius: 14, y: 6)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(1, contentMode: .fit)
    }

    @ViewBuilder
    private func cellView(index: Int, size: CGFloat, candidates: Set<Int>) -> some View {
        if game.cells.indices.contains(index) {
            let cell = game.cells[index]
            let effectiveDigit = draggedDigit ?? game.activeDigit
            let isSameDigit = effectiveDigit != nil && cell.value == effectiveDigit
            let isHovered = dropTargetIndex == index
            let canDropHere = isHovered && game.canDrop(at: index)
            let isDropGuide: Bool = {
                guard let target = dropTargetIndex, target != index else { return false }
                return SudokuGeometry.row(index) == SudokuGeometry.row(target)
                    || SudokuGeometry.col(index) == SudokuGeometry.col(target)
            }()

            CellView(
                index: index,
                cell: cell,
                size: size,
                isSelected: game.selectedIndex == index,
                isRelated: game.isRelated(index),
                isSameDigit: isSameDigit,
                isCandidate: candidates.contains(index),
                isWrong: game.isWrong(index),
                isDropTarget: canDropHere,
                isDropBlocked: isHovered && !canDropHere,
                isDropGuide: isDropGuide,
                previewDigit: draggedDigit,
                previewIsNote: game.notesMode,
                activeDigit: effectiveDigit
            )
        }
    }
}

/// Dibuja las 8 líneas interiores: o bien las finas, o bien las que separan bloques 3x3.
struct GridLines: Shape {
    let thick: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let step = rect.width / 9
        for i in 1..<9 {
            let isBlockLine = i % 3 == 0
            if isBlockLine != thick { continue }
            let position = CGFloat(i) * step
            path.move(to: CGPoint(x: position, y: 0))
            path.addLine(to: CGPoint(x: position, y: rect.height))
            path.move(to: CGPoint(x: 0, y: position))
            path.addLine(to: CGPoint(x: rect.width, y: position))
        }
        return path
    }
}
