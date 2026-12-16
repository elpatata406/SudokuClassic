import SwiftUI
import UIKit

/// Modal estilo "anuncio" que se muestra 5 segundos al completar un Sudoku.
/// Reproduce fielmente la estética de papel blanco, corazones en lápiz/cera rosa
/// y tipografía manuscrita en grafito de la referencia.
struct CompletionAdOverlay: View {
    let message: String
    let onClose: () -> Void

    @State private var remainingSeconds = 5
    @State private var appeared = false

    private let countdownTimer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private static let charcoalInk = Color(hex: 0x2F2F2F)
    private static let blushFill = Color(hex: 0xF6BDCE)
    private static let pastelOutline = Color(hex: 0xF4A3C0)
    private static let roseFill = Color(hex: 0xDF6B97)
    private static let midPink = Color(hex: 0xEB7FA5)
    private static let hotMagenta = Color(hex: 0xDF1679)
    private static let peachFill = Color(hex: 0xFDE6DE)
    private static let peachStroke = Color(hex: 0xF5C4B6)

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()

            // Ilustración artesanal de corazones alrededor de los márgenes
            GeometryReader { geo in
                Canvas { context, size in
                    drawMarginHearts(in: &context, size: size)
                }
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

            // Mensaje central en grafito con estética manuscrita
            Text(message)
                .font(handwrittenFont(size: message.count > 55 ? 25 : 31))
                .foregroundColor(Self.charcoalInk)
                .multilineTextAlignment(.center)
                .lineSpacing(6)
                .minimumScaleFactor(0.65)
                .padding(.horizontal, 42)
                .scaleEffect(appeared ? 1 : 0.96)
                .opacity(appeared ? 1 : 0)

            // Barra superior: etiqueta discreta y cuenta atrás / botón X
            VStack {
                HStack {
                    Text("Anuncio")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundColor(Color(hex: 0x9A9AA0))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(
                            Capsule()
                                .stroke(Color(hex: 0xE8DCE1), lineWidth: 1)
                        )

                    Spacer()

                    closeOrCountdownButton
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)

                Spacer()
            }
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.28)) {
                appeared = true
            }
        }
        .onReceive(countdownTimer) { _ in
            guard remainingSeconds > 0 else { return }
            withAnimation(.easeInOut(duration: 0.2)) {
                remainingSeconds -= 1
            }
        }
    }

    // MARK: - Botón superior derecho (cuenta atrás 3s -> X)

    @ViewBuilder
    private var closeOrCountdownButton: some View {
        if remainingSeconds > 0 {
            ZStack {
                Circle()
                    .stroke(Color(hex: 0xF2D5DF), lineWidth: 2.5)

                Circle()
                    .trim(from: 0, to: CGFloat(remainingSeconds) / 5.0)
                    .stroke(Self.roseFill, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.3), value: remainingSeconds)

                Text("\(remainingSeconds)")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(Self.charcoalInk)
            }
            .frame(width: 38, height: 38)
            .padding(3)
            .accessibilityLabel("Espera \(remainingSeconds) segundos")
        } else {
            Button {
                Haptics.impact(.light)
                onClose()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Self.charcoalInk)
                    .frame(width: 38, height: 38)
                    .background(
                        Circle()
                            .fill(Color.white)
                            .overlay(
                                Circle().stroke(Color(hex: 0xE6CFD7), lineWidth: 1.5)
                            )
                    )
            }
            .buttonStyle(PressableButtonStyle())
            .frame(width: 44, height: 44)
            .transition(.scale(scale: 0.8).combined(with: .opacity))
            .accessibilityLabel("Cerrar anuncio")
        }
    }

    private func handwrittenFont(size: CGFloat) -> Font {
        if UIFont(name: "Noteworthy-Bold", size: size) != nil {
            return .custom("Noteworthy-Bold", size: size)
        }
        if UIFont(name: "BradleyHandITCTT-Bold", size: size) != nil {
            return .custom("BradleyHandITCTT-Bold", size: size)
        }
        return .system(size: size, weight: .semibold, design: .rounded)
    }

    // MARK: - Dibujo de corazones estilo cera / lápiz

    private func drawMarginHearts(in context: inout GraphicsContext, size: CGSize) {
        let w = size.width
        let h = size.height
        let unit = min(w, h)

        // 1) Acento melocotón en el borde superior izquierdo
        drawCrayonHeart(
            in: &context,
            center: CGPoint(x: w * 0.01, y: h * 0.22),
            size: unit * 0.24,
            angle: .degrees(-26),
            fill: Self.peachFill,
            stroke: Self.peachStroke,
            strokeWidth: 3.5,
            strokeOffset: CGSize(width: 6, height: -3)
        )

        // 2) Corazón pequeño asomando arriba al centro
        drawCrayonHeart(
            in: &context,
            center: CGPoint(x: w * 0.50, y: h * 0.04),
            size: unit * 0.16,
            angle: .degrees(40),
            fill: Self.blushFill,
            stroke: nil,
            strokeWidth: 0
        )

        // 3) Corazón medio arriba-izquierda (trazo exterior + relleno pequeño interior)
        let topLeftCenter = CGPoint(x: w * 0.27, y: h * 0.25)
        drawCrayonHeart(
            in: &context,
            center: topLeftCenter,
            size: unit * 0.22,
            angle: .degrees(-12),
            fill: nil,
            stroke: Self.midPink,
            strokeWidth: 4.5
        )
        drawCrayonHeart(
            in: &context,
            center: CGPoint(x: topLeftCenter.x + 1, y: topLeftCenter.y + 3),
            size: unit * 0.105,
            angle: .degrees(-12),
            fill: Self.midPink,
            stroke: nil,
            strokeWidth: 0
        )

        // 4) Corazón grande arriba-derecha (relleno rosa + contorno claro desplazado)
        drawCrayonHeart(
            in: &context,
            center: CGPoint(x: w * 0.74, y: h * 0.22),
            size: unit * 0.34,
            angle: .degrees(20),
            fill: Self.roseFill,
            stroke: Self.pastelOutline,
            strokeWidth: 4.0,
            strokeOffset: CGSize(width: -11, height: -4)
        )

        // 5) Corazón concéntrico asomando por el borde derecho
        let midRightCenter = CGPoint(x: w * 0.96, y: h * 0.54)
        drawCrayonHeart(
            in: &context,
            center: midRightCenter,
            size: unit * 0.36,
            angle: .degrees(-20),
            fill: Self.blushFill.opacity(0.65),
            stroke: Self.midPink,
            strokeWidth: 4.5,
            strokeOffset: CGSize(width: 4, height: 2)
        )
        drawCrayonHeart(
            in: &context,
            center: CGPoint(x: midRightCenter.x + 4, y: midRightCenter.y + 3),
            size: unit * 0.17,
            angle: .degrees(-20),
            fill: Self.roseFill,
            stroke: nil,
            strokeWidth: 0
        )

        // 6) Corazón protagonista abajo-izquierda (pastel + trazo magenta desplazado)
        drawCrayonHeart(
            in: &context,
            center: CGPoint(x: w * 0.26, y: h * 0.72),
            size: unit * 0.42,
            angle: .degrees(-24),
            fill: Self.blushFill,
            stroke: Self.hotMagenta,
            strokeWidth: 4.2,
            strokeOffset: CGSize(width: 10, height: -8)
        )

        // 7) Corazón vibrante asomando abajo-derecha
        let bottomRightCenter = CGPoint(x: w * 0.68, y: h * 0.95)
        drawCrayonHeart(
            in: &context,
            center: bottomRightCenter,
            size: unit * 0.34,
            angle: .degrees(22),
            fill: Self.blushFill.opacity(0.75),
            stroke: nil,
            strokeWidth: 0
        )
        drawCrayonHeart(
            in: &context,
            center: CGPoint(x: bottomRightCenter.x + 2, y: bottomRightCenter.y + 4),
            size: unit * 0.23,
            angle: .degrees(22),
            fill: Self.hotMagenta,
            stroke: nil,
            strokeWidth: 0
        )
    }

    private func drawCrayonHeart(
        in context: inout GraphicsContext,
        center: CGPoint,
        size: CGFloat,
        angle: Angle,
        fill: Color?,
        stroke: Color?,
        strokeWidth: CGFloat,
        strokeOffset: CGSize = .zero
    ) {
        if let fill = fill {
            let fillPath = organicHeartPath(size: size, variant: 0)
            var fillCtx = context
            fillCtx.translateBy(x: center.x, y: center.y)
            fillCtx.rotate(by: angle)
            fillCtx.fill(fillPath, with: .color(fill))
        }

        if let stroke = stroke, strokeWidth > 0 {
            let primaryStroke = organicHeartPath(size: size * 0.92, variant: 1)
            let grainStroke = organicHeartPath(size: size * 0.935, variant: 2)

            var strokeCtx = context
            strokeCtx.translateBy(x: center.x + strokeOffset.width, y: center.y + strokeOffset.height)
            strokeCtx.rotate(by: angle)
            strokeCtx.stroke(
                primaryStroke,
                with: .color(stroke),
                style: StrokeStyle(lineWidth: strokeWidth, lineCap: .round, lineJoin: .round)
            )
            strokeCtx.stroke(
                grainStroke,
                with: .color(stroke.opacity(0.45)),
                style: StrokeStyle(lineWidth: max(1.5, strokeWidth * 0.55), lineCap: .round, lineJoin: .round)
            )
        }
    }

    /// Corazón ligeramente asimétrico para evitar trazos geométricos rígidos.
    private func organicHeartPath(size: CGFloat, variant: Int) -> Path {
        let s = size * 0.5
        let wobbleX: CGFloat = variant == 1 ? 0.03 : (variant == 2 ? -0.025 : 0.0)
        let wobbleY: CGFloat = variant == 1 ? -0.02 : (variant == 2 ? 0.02 : 0.0)

        var path = Path()
        path.move(to: CGPoint(x: 0, y: s * (0.86 + wobbleY)))

        // Lado izquierdo
        path.addCurve(
            to: CGPoint(x: -s * (0.98 + wobbleX), y: -s * 0.16),
            control1: CGPoint(x: -s * 0.52, y: s * 0.56),
            control2: CGPoint(x: -s * 1.04, y: s * 0.24)
        )
        path.addCurve(
            to: CGPoint(x: 0, y: -s * (0.34 - wobbleY)),
            control1: CGPoint(x: -s * 0.92, y: -s * 0.84),
            control2: CGPoint(x: -s * 0.24, y: -s * 0.86)
        )

        // Lado derecho (sutilmente distinto para un trazo manual)
        path.addCurve(
            to: CGPoint(x: s * (0.96 - wobbleX), y: -s * 0.20),
            control1: CGPoint(x: s * 0.26, y: -s * 0.88),
            control2: CGPoint(x: s * 0.96, y: -s * 0.80)
        )
        path.addCurve(
            to: CGPoint(x: 0, y: s * (0.86 + wobbleY)),
            control1: CGPoint(x: s * 1.02, y: s * 0.26),
            control2: CGPoint(x: s * 0.48, y: s * 0.58)
        )

        path.closeSubpath()
        return path
    }
}
