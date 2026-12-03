import SwiftUI

struct WelcomeView: View {
    let onNext: () -> Void
    @State private var logoScale: CGFloat = 0.7
    @State private var logoOpacity: Double = 0.0
    @State private var textOffset: CGFloat = 20
    @State private var pulse: Bool = false

    var body: some View {
        VStack {
            Spacer()

            // Logo circular con glow
            ZStack {
                Circle()
                    .fill(NyxelPalette.accent.opacity(0.15))
                    .frame(width: 180, height: 180)
                    .scaleEffect(pulse ? 1.2 : 1.0)
                    .opacity(pulse ? 0.3 : 0.6)
                Circle()
                    .fill(NyxelPalette.accent.opacity(0.25))
                    .frame(width: 140, height: 140)
                Image(systemName: "bolt.horizontal.circle.fill")
                    .font(.system(size: 90, weight: .bold))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [NyxelPalette.accentHi, NyxelPalette.accent],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
                    .shadow(color: NyxelPalette.accent, radius: 24)
            }
            .scaleEffect(logoScale)
            .opacity(logoOpacity)

            Spacer().frame(height: NyxelSpacing.xxl)

            VStack(spacing: NyxelSpacing.md) {
                Text("NYXEL")
                    .font(.system(size: 42, weight: .heavy, design: .rounded))
                    .tracking(8)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [NyxelPalette.accentHi, NyxelPalette.accent],
                            startPoint: .leading, endPoint: .trailing
                        )
                    )

                Text("EXTERNAL")
                    .font(.system(size: 14, weight: .semibold))
                    .tracking(12)
                    .foregroundStyle(NyxelPalette.textSecondary)

                Text("La próxima generación de modificación visual para iOS")
                    .font(NyxelType.subtitle)
                    .foregroundStyle(NyxelPalette.textMuted)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, NyxelSpacing.xl)
                    .padding(.top, NyxelSpacing.lg)
            }
            .offset(y: textOffset)
            .opacity(logoOpacity)

            Spacer()

            VStack(spacing: NyxelSpacing.md) {
                NyxelButton(title: "Empezar", icon: "arrow.right", action: onNext)
                Text("Al continuar aceptas los términos de uso")
                    .font(NyxelType.caption)
                    .foregroundStyle(NyxelPalette.textMuted)
            }
            .padding(.horizontal, NyxelSpacing.xl)
            .padding(.bottom, NyxelSpacing.xxl)
            .opacity(logoOpacity)
        }
        .onAppear {
            withAnimation(.spring(response: 0.8, dampingFraction: 0.6)) {
                logoScale = 1.0
                logoOpacity = 1.0
                textOffset = 0
            }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
    }
}
