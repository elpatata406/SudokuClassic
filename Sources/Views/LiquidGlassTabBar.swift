import SwiftUI

enum AppTab: Int, CaseIterable, Identifiable {
    case classic
    case giant25
    case samurai

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .classic: return "Clásico"
        case .giant25: return "25×25"
        case .samurai: return "Samurai"
        }
    }

    var icon: String {
        switch self {
        case .classic: return "square.grid.3x3.fill"
        case .giant25: return "grid"
        case .samurai: return "square.on.square.fill"
        }
    }
}

/// Barra inferior flotante con estética Liquid Glass (cápsula translúcida con
/// desenfoque real, borde especular, gota activa animada y arrastre horizontal
/// para deslizar suavemente entre pestañas como en Teléfono / Contactos de iOS).
struct LiquidGlassTabBar: View {
    @Binding var selection: AppTab
    @Environment(\.colorScheme) private var colorScheme

    @State private var dragIndex: CGFloat?

    private let tabs = AppTab.allCases

    var body: some View {
        GeometryReader { geo in
            let horizontalInset: CGFloat = 5
            let verticalInset: CGFloat = 5
            let usableWidth = max(1, geo.size.width - horizontalInset * 2)
            let slotWidth = usableWidth / CGFloat(tabs.count)
            let activeFloat = dragIndex ?? CGFloat(selection.rawValue)
            let indicatorWidth = max(1, slotWidth)
            let indicatorX = horizontalInset + activeFloat * slotWidth + indicatorWidth * 0.5
            let isDragging = dragIndex != nil

            ZStack(alignment: .leading) {
                // Cápsula de cristal translúcida flotante
                glassCapsuleBackground

                // Lente/gota activa con animación fluida y efecto lupa sutil al deslizar
                Capsule(style: .continuous)
                    .fill(activeLensFill)
                    .overlay(
                        Capsule(style: .continuous)
                            .stroke(activeLensBorder, lineWidth: 1)
                    )
                    .shadow(
                        color: Color.black.opacity(colorScheme == .dark ? 0.36 : 0.10),
                        radius: isDragging ? 10 : 6,
                        y: isDragging ? 4 : 2
                    )
                    .frame(width: indicatorWidth, height: max(1, geo.size.height - verticalInset * 2))
                    .scaleEffect(isDragging ? 1.04 : 1.0)
                    .position(x: indicatorX, y: geo.size.height * 0.5)
                    .animation(
                        isDragging ? .interactiveSpring(response: 0.16, dampingFraction: 0.85) : .spring(response: 0.38, dampingFraction: 0.78),
                        value: indicatorX
                    )
                    .animation(.spring(response: 0.25, dampingFraction: 0.72), value: isDragging)

                // Pestañas
                HStack(spacing: 0) {
                    ForEach(tabs) { tab in
                        let distance = abs(activeFloat - CGFloat(tab.rawValue))
                        let emphasis = max(0, 1 - distance)
                        Button {
                            select(tab)
                        } label: {
                            VStack(spacing: 3) {
                                Image(systemName: tab.icon)
                                    .font(.system(size: 17 + emphasis * 1.5, weight: emphasis > 0.5 ? .bold : .medium))
                                Text(tab.title)
                                    .font(.system(size: 10.5, weight: emphasis > 0.5 ? .bold : .semibold, design: .rounded))
                            }
                            .foregroundColor(labelColor(emphasis: emphasis))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(tab.title)
                        .accessibilityAddTraits(selection == tab ? .isSelected : [])
                    }
                }
                .padding(.horizontal, horizontalInset)
            }
            .gesture(
                DragGesture(minimumDistance: 6)
                    .onChanged { value in
                        let raw = (value.location.x - horizontalInset) / slotWidth - 0.5
                        let clamped = min(CGFloat(tabs.count - 1), max(0, raw))
                        dragIndex = clamped

                        let nearestRaw = Int(round(clamped))
                        if let nearest = AppTab(rawValue: nearestRaw), nearest != selection {
                            Haptics.selection()
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                                selection = nearest
                            }
                        }
                    }
                    .onEnded { value in
                        let predicted = (value.predictedEndLocation.x - horizontalInset) / slotWidth - 0.5
                        let clamped = min(CGFloat(tabs.count - 1), max(0, predicted))
                        let targetRaw = Int(round(clamped))
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                            if let target = AppTab(rawValue: targetRaw) {
                                selection = target
                            }
                            dragIndex = nil
                        }
                    }
            )
        }
        .frame(height: 62)
        .padding(.horizontal, 26)
    }

    private func select(_ tab: AppTab) {
        guard selection != tab else { return }
        Haptics.selection()
        withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
            selection = tab
        }
    }

    private var glassCapsuleBackground: some View {
        Capsule(style: .continuous)
            .fill(.ultraThinMaterial)
            .overlay(
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: colorScheme == .dark
                                ? [Color.white.opacity(0.14), Color.white.opacity(0.04)]
                                : [Color.white.opacity(0.72), Color.white.opacity(0.42)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            )
            .overlay(
                Capsule(style: .continuous)
                    .stroke(
                        LinearGradient(
                            colors: colorScheme == .dark
                                ? [Color.white.opacity(0.34), Color.white.opacity(0.08), Color.white.opacity(0.18)]
                                : [Color.white.opacity(0.95), Color.black.opacity(0.06), Color.white.opacity(0.65)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.1
                    )
            )
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.14),
                radius: 20,
                x: 0,
                y: 10
            )
            .shadow(
                color: Color.black.opacity(colorScheme == .dark ? 0.25 : 0.05),
                radius: 4,
                x: 0,
                y: 2
            )
    }

    private var activeLensFill: LinearGradient {
        LinearGradient(
            colors: colorScheme == .dark
                ? [Color.white.opacity(0.24), Color.white.opacity(0.10)]
                : [Color.white.opacity(0.95), Color.white.opacity(0.76)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private var activeLensBorder: LinearGradient {
        LinearGradient(
            colors: colorScheme == .dark
                ? [Color.white.opacity(0.40), Color.white.opacity(0.06)]
                : [Color.white.opacity(1.0), Color.black.opacity(0.06)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private func labelColor(emphasis: CGFloat) -> Color {
        if emphasis > 0.45 {
            return Theme.accent
        }
        return colorScheme == .dark ? Color.white.opacity(0.68) : Color.primary.opacity(0.58)
    }
}
