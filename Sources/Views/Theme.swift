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
    static let background = Color.adaptive(light: 0xF5F4EE, dark: 0x0F1117)
    static let card = Color.adaptive(light: 0xFFFFFF, dark: 0x191C24)
    static let cardBorder = Color.adaptive(light: 0xE5E2D7, dark: 0x292D3A)
    static let boardBackground = Color.adaptive(light: 0xFFFFFF, dark: 0x141720)
    static let subgridTint = Color.adaptive(light: 0xF7F6F1, dark: 0x191D29)
    static let accent = Color.adaptive(light: 0x2B4AE2, dark: 0x7892FF)
    static let gridThin = Color.adaptive(light: 0xDDDAD0, dark: 0x2B3040)
    static let gridThick = Color.adaptive(light: 0x232738, dark: 0xA8B0CE)
    static let givenInk = Color.adaptive(light: 0x1D202C, dark: 0xECEEF5)
    static let hintGreen = Color.adaptive(light: 0x1A9E62, dark: 0x3DDC97)
    static let danger = Color.adaptive(light: 0xD9383E, dark: 0xFF6369)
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
            .background(
                Capsule()
                    .fill(Theme.accent.opacity(0.10))
                    .overlay(
                        Capsule().stroke(Theme.accent.opacity(0.18), lineWidth: 1)
                    )
            )
        }
        .buttonStyle(PressableButtonStyle())
    }
}
