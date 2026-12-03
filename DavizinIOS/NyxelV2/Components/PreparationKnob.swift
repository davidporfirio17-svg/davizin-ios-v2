import SwiftUI

/// La perilla firma de Jarvis. Dos estados:
///  - IDLE/PREPARAR: el usuario pulsa, pasa a "preparando" (carga a 40%)
///  - EN 40% LISTO: el botón revela "ACTIVAR"; el usuario debe pulsar de nuevo
///  - ACTIVADO: muestra "DESACTIVAR"
///
/// El patrón "nada se escribe hasta ACTIVAR al 40%" es signature de Jarvis.
struct PreparationKnob: View {
    enum Phase { case idle, preparing, ready, activating, active }

    @State var phase: Phase = .idle
    @State private var preparationProgress: Double = 0.0
    @State private var ringRotation: Double = 0

    var label: String   // ej. "AIM" o "HOLO"

    var body: some View {
        VStack(spacing: 20) {
            Text(label)
                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                .tracking(4)
                .foregroundStyle(NyxelPalette.textMuted)

            ZStack {
                // Rings de fondo
                Circle()
                    .stroke(NyxelPalette.border, lineWidth: 1)
                    .frame(width: 230, height: 230)
                Circle()
                    .stroke(NyxelPalette.border.opacity(0.5), lineWidth: 0.5)
                    .frame(width: 210, height: 210)

                // Ring de progreso (fase preparing/activating)
                if phase == .preparing || phase == .activating {
                    Circle()
                        .trim(from: 0, to: preparationProgress)
                        .stroke(
                            AngularGradient(colors: [NyxelPalette.accentHi, NyxelPalette.accent], center: .center),
                            style: StrokeStyle(lineWidth: 4, lineCap: .round)
                        )
                        .frame(width: 220, height: 220)
                        .rotationEffect(.degrees(-90))
                        .shadow(color: NyxelPalette.accent, radius: 12)
                }

                // Marca del 40% (solo visible en preparing)
                if phase == .preparing || phase == .ready {
                    Mark40Degrees()
                }

                // Hexágono central
                ZStack {
                    HexagonShape()
                        .fill(buttonFillColor)
                    HexagonShape()
                        .stroke(buttonStrokeColor, lineWidth: 2)
                        .shadow(color: buttonStrokeColor, radius: 16)

                    VStack(spacing: 4) {
                        Image(systemName: buttonIcon)
                            .font(.system(size: 32, weight: .black))
                            .foregroundStyle(NyxelPalette.deep)
                        Text(buttonLabel)
                            .font(.system(size: 11, weight: .heavy, design: .monospaced))
                            .tracking(2)
                            .foregroundStyle(NyxelPalette.deep)
                    }
                }
                .frame(width: 140, height: 140)
                .rotationEffect(.degrees(phase == .ready ? 0 : 0))
                .onTapGesture { handleTap() }
                .scaleEffect(phase == .active ? 0.95 : 1.0)
                .animation(.spring(response: 0.4), value: phase)
            }

            // Status line
            Text(statusLine)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(statusColor)
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.horizontal, 20)
                .multilineTextAlignment(.center)
        }
    }

    // ───────────────────────────────────────────────

    private var buttonLabel: String {
        switch phase {
        case .idle:       return "PREPARAR"
        case .preparing:  return "..."
        case .ready:      return "ACTIVAR"
        case .activating: return "..."
        case .active:     return "DESACTIVAR"
        }
    }
    private var buttonIcon: String {
        switch phase {
        case .idle:       return "bolt.fill"
        case .preparing:  return "hourglass"
        case .ready:      return "bolt.horizontal.fill"
        case .activating: return "hourglass"
        case .active:     return "bolt.slash.fill"
        }
    }
    private var buttonFillColor: Color {
        switch phase {
        case .idle:       return NyxelPalette.accent
        case .preparing:  return NyxelPalette.warning
        case .ready:      return NyxelPalette.accentHi
        case .activating: return NyxelPalette.warning
        case .active:     return NyxelPalette.success
        }
    }
    private var buttonStrokeColor: Color { buttonFillColor }

    private var statusLine: String {
        switch phase {
        case .idle:
            return "Toca PREPARAR para cargar el paquete en memoria."
        case .preparing:
            return "Preparando paquete... \(Int(preparationProgress * 100))%"
        case .ready:
            return "Paquete listo en memoria. NADA se ha escrito en el juego.\nPulsa ACTIVAR al 40% para aplicar."
        case .activating:
            return "Aplicando parche..."
        case .active:
            return "PATCH ACTIVO. Toca DESACTIVAR para restaurar el juego."
        }
    }
    private var statusColor: Color {
        switch phase {
        case .idle:      return NyxelPalette.textMuted
        case .preparing: return NyxelPalette.warning
        case .ready:     return NyxelPalette.accent
        case .activating:return NyxelPalette.warning
        case .active:    return NyxelPalette.success
        }
    }

    private func handleTap() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        switch phase {
        case .idle:
            phase = .preparing
            preparationProgress = 0
            withAnimation(.easeInOut(duration: 1.4)) {
                preparationProgress = 0.4
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                withAnimation(.spring(response: 0.3)) {
                    phase = .ready
                }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        case .ready:
            phase = .activating
            withAnimation(.easeInOut(duration: 1.0)) {
                preparationProgress = 1.0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                withAnimation(.spring(response: 0.3)) {
                    phase = .active
                }
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        case .active:
            withAnimation(.easeInOut(duration: 0.3)) {
                phase = .idle
                preparationProgress = 0
            }
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        default: break
        }
    }
}

/// Marca visual del 40% en el anillo (línea gruesa radial).
private struct Mark40Degrees: View {
    var body: some View {
        GeometryReader { geo in
            let center = CGPoint(x: geo.size.width/2, y: geo.size.height/2)
            let angle: Double = -.pi/2 + (2 * .pi) * 0.4 // 40% del circulo
            let inner = CGPoint(
                x: center.x + CGFloat(cos(angle)) * 112,
                y: center.y + CGFloat(sin(angle)) * 112
            )
            let outer = CGPoint(
                x: center.x + CGFloat(cos(angle)) * 130,
                y: center.y + CGFloat(sin(angle)) * 130
            )
            Path { p in
                p.move(to: inner); p.addLine(to: outer)
            }
            .stroke(NyxelPalette.accent, lineWidth: 2)
            .shadow(color: NyxelPalette.accent, radius: 4)
            // etiqueta "40%"
            Text("40%")
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(NyxelPalette.accent)
                .position(
                    x: center.x + CGFloat(cos(angle)) * 144,
                    y: center.y + CGFloat(sin(angle)) * 144
                )
        }
    }
}
