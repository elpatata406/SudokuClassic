import SwiftUI

/// Teclado numérico inferior (1-9). Admite pulsación directa o arrastrar el número a una casilla.
struct NumberPadView: View {
    @EnvironmentObject private var game: GameViewModel
    let draggedDigit: Int?
    let onDragChanged: (Int, CGPoint) -> Void
    let onDragEnded: (Int, CGPoint) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...9, id: \.self) { digit in
                NumberKey(
                    digit: digit,
                    remaining: game.remainingCount(of: digit),
                    isActive: game.activeDigit == digit,
                    isBeingDragged: draggedDigit == digit,
                    notesMode: game.notesMode,
                    isPlayable: game.state == .playing,
                    onTap: { game.inputDigit(digit) },
                    onDragChanged: { location in onDragChanged(digit, location) },
                    onDragEnded: { location in onDragEnded(digit, location) }
                )
            }
        }
    }
}

private struct NumberKey: View {
    let digit: Int
    let remaining: Int
    let isActive: Bool
    let isBeingDragged: Bool
    let notesMode: Bool
    let isPlayable: Bool
    let onTap: () -> Void
    let onDragChanged: (CGPoint) -> Void
    let onDragEnded: (CGPoint) -> Void

    @State private var isPressed = false
    @State private var isDragging = false

    private var isEnabled: Bool {
        remaining > 0 && isPlayable
    }

    var body: some View {
        VStack(spacing: 2) {
            Text("\(digit)")
                .font(.system(size: 27, weight: .semibold, design: .rounded))
            Text(remaining > 0 ? "\(remaining)" : " ")
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .opacity(0.7)
        }
        .foregroundColor(isActive ? Color.white : Theme.accent)
        .frame(maxWidth: .infinity)
        .frame(height: 64)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(isActive ? Theme.accent : Theme.card)
                .shadow(color: Color.black.opacity(isActive ? 0.14 : 0.05), radius: 3, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(
                    notesMode ? Theme.accent.opacity(0.6) : (isActive ? Color.clear : Theme.cardBorder),
                    style: notesMode
                        ? StrokeStyle(lineWidth: 1.4, dash: [3.5, 3])
                        : StrokeStyle(lineWidth: 1)
                )
        )
        .scaleEffect(isBeingDragged ? 0.88 : (isPressed ? 0.93 : 1.0))
        .opacity(remaining == 0 ? 0.32 : (isBeingDragged ? 0.45 : 1.0))
        .animation(.spring(response: 0.22, dampingFraction: 0.65), value: isPressed)
        .animation(.easeOut(duration: 0.14), value: isBeingDragged)
        .contentShape(Rectangle())
        .onChange(of: isEnabled) { enabled in
            if !enabled {
                isPressed = false
                isDragging = false
            }
        }
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .named("GameSpace"))
                .onChanged { value in
                    guard isEnabled else { return }
                    let dist = hypot(value.translation.width, value.translation.height)
                    if !isPressed {
                        isPressed = true
                    }
                    if isDragging || dist >= 8 {
                        if !isDragging {
                            isDragging = true
                            Haptics.impact(.light)
                        }
                        onDragChanged(value.location)
                    }
                }
                .onEnded { value in
                    let wasDragging = isDragging
                    isPressed = false
                    isDragging = false
                    guard isEnabled else { return }
                    if wasDragging {
                        onDragEnded(value.location)
                    } else {
                        onTap()
                    }
                }
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Número \(digit), quedan \(remaining)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if isEnabled { onTap() } }
    }
}
