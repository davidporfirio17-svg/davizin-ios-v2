import SwiftUI

/// Botón con 4 variantes: primary, secondary, danger, ghost.
/// Haptic feedback incluido al tocar.
struct NyxelButton: View {
    enum Style { case primary, secondary, danger, ghost }

    let title: String
    var icon: String? = nil
    var style: Style = .primary
    var isLoading: Bool = false
    var isEnabled: Bool = true
    let action: () -> Void

    @State private var isPressed = false

    var body: some View {
        Button(action: {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            action()
        }) {
            HStack(spacing: NyxelSpacing.sm) {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(textColor)
                        .scaleEffect(0.85)
                } else if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .semibold))
                }
                Text(title)
                    .font(NyxelType.bodyBold)
            }
            .foregroundStyle(textColor)
            .padding(.horizontal, NyxelSpacing.xl)
            .padding(.vertical, NyxelSpacing.md + 2)
            .frame(maxWidth: .infinity)
            .background(background)
            .overlay(border)
            .clipShape(RoundedRectangle(cornerRadius: NyxelRadius.md, style: .continuous))
            .shadow(color: shadowColor, radius: isPressed ? 4 : 10, y: isPressed ? 1 : 4)
            .scaleEffect(isPressed ? 0.98 : 1.0)
            .opacity(isEnabled ? 1.0 : 0.4)
        }
        .disabled(!isEnabled || isLoading)
        .onLongPressGesture(minimumDuration: 0, pressing: { pressing in
            withAnimation(.spring(response: 0.3, dampingFraction: 0.65)) {
                isPressed = pressing
            }
        }, perform: {})
    }

    private var textColor: Color {
        switch style {
        case .primary:   return NyxelPalette.deep
        case .secondary: return NyxelPalette.textPrimary
        case .danger:    return NyxelPalette.textPrimary
        case .ghost:     return NyxelPalette.accent
        }
    }

    @ViewBuilder private var background: some View {
        switch style {
        case .primary:
            LinearGradient(
                colors: [NyxelPalette.accentHi, NyxelPalette.accent, NyxelPalette.accentDeep],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        case .secondary:
            NyxelPalette.surfaceHi
        case .danger:
            LinearGradient(
                colors: [NyxelPalette.danger, NyxelPalette.danger.opacity(0.8)],
                startPoint: .top, endPoint: .bottom
            )
        case .ghost:
            Color.clear
        }
    }

    private var border: some View {
        RoundedRectangle(cornerRadius: NyxelRadius.md, style: .continuous)
            .stroke(
                style == .ghost ? NyxelPalette.accent.opacity(0.6) : Color.clear,
                lineWidth: 1
            )
    }

    private var shadowColor: Color {
        switch style {
        case .primary: return NyxelPalette.accent.opacity(0.35)
        case .danger:  return NyxelPalette.danger.opacity(0.35)
        default:       return .clear
        }
    }
}

/// Pill informativo (tag / badge).
struct NyxelPill: View {
    let text: String
    var icon: String? = nil
    var color: Color = NyxelPalette.accent

    var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon).font(.system(size: 10, weight: .semibold)) }
            Text(text).font(NyxelType.micro)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background(color.opacity(0.15))
        .overlay(
            Capsule().stroke(color.opacity(0.35), lineWidth: 0.5)
        )
        .clipShape(Capsule())
    }
}
