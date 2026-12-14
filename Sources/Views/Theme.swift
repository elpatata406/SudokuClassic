import SwiftUI
import UIKit

// MARK: - Colores

extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: opacity
        )
    }

    /// Color que cambia solo entre modo claro y modo oscuro.
    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255.0,
                green: CGFloat((hex >> 8) & 0xFF) / 255.0,
                blue: CGFloat(hex & 0xFF) / 255.0,
                alpha: 1.0
            )
        })
    }
}

enum Theme {
    static let background = Color.adaptive(light: 0xF2F3F8, dark: 0x0B0C10)
    static let card = Color.adaptive(light: 0xFFFFFF, dark: 0x1A1C23)
    static let boardBackground = Color.adaptive(light: 0xFFFFFF, dark: 0x15171D)
    static let accent = Color.adaptive(light: 0x3D5AFE, dark: 0x7B93FF)
    static let gridThin = Color.adaptive(light: 0xD3D6E0, dark: 0x2E313C)
    static let gridThick = Color.adaptive(light: 0x2B2F45, dark: 0xB9BFD8)
    static let hintGreen = Color.adaptive(light: 0x1FAE6B, dark: 0x3DDC97)
    static let danger = Color.adaptive(light: 0xE5484D, dark: 0xFF6369)
}

// MARK: - Estilos de botón

/// Efecto de "pulsación" con muelle.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.93 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

struct PrimaryButton: View {
    let title: String
    let systemName: String
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.impact(.medium)
            action()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: systemName)
                Text(title)
            }
            .font(.system(size: 18, weight: .bold, design: .rounded))
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(Capsule().fill(Theme.accent))
        }
        .buttonStyle(PressableButtonStyle())
    }
}

struct SecondaryButton: View {
    let title: String
    let systemName: String
    let action: () -> Void

    var body: some View {
        Button {
            Haptics.impact(.light)
            action()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: systemName)
                Text(title)
            }
            .font(.system(size: 16, weight: .semibold, design: .rounded))
            .foregroundColor(Theme.accent)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(Capsule().fill(Theme.accent.opacity(0.12)))
        }
        .buttonStyle(PressableButtonStyle())
    }
}
