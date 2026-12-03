import SwiftUI

/// Tarjeta con efecto glassmorphism + glow azul en el borde.
/// Uso: GlassCard { Text("hola") }
struct GlassCard<Content: View>: View {
    var padding: CGFloat = NyxelSpacing.xl
    var radius: CGFloat = NyxelRadius.xl
    var borderGlow: Bool = true
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(NyxelPalette.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        NyxelPalette.accentSoft(0.06),
                                        .clear,
                                        NyxelPalette.accentSoft(0.04),
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .stroke(
                        borderGlow
                            ? NyxelPalette.accent.opacity(0.28)
                            : NyxelPalette.border,
                        lineWidth: 1
                    )
            )
            .shadow(
                color: borderGlow ? NyxelPalette.accent.opacity(0.18) : .clear,
                radius: 16, x: 0, y: 4
            )
    }
}
