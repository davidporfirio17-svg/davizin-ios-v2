import SwiftUI

struct SecureEnclaveView: View {
    let onNext: () -> Void
    @State private var phase: Int = 0
    @State private var bindingComplete: Bool = false

    private let steps = [
        ("lock.shield.fill",          "Generando llave única"),
        ("cpu.fill",                  "Anclando a Secure Enclave"),
        ("checkmark.shield.fill",     "Verificando integridad"),
        ("checkmark.circle.fill",     "Vinculación completa"),
    ]

    var body: some View {
        VStack(spacing: NyxelSpacing.xl) {
            Spacer()

            header

            Spacer().frame(height: NyxelSpacing.xl)

            GlassCard {
                VStack(alignment: .leading, spacing: NyxelSpacing.lg) {
                    ForEach(0..<steps.count, id: \.self) { i in
                        stepRow(index: i)
                    }
                }
            }
            .padding(.horizontal, NyxelSpacing.xl)

            Spacer()

            NyxelButton(
                title: bindingComplete ? "Continuar" : "Espera...",
                icon: bindingComplete ? "arrow.right" : nil,
                isEnabled: bindingComplete,
                action: onNext
            )
            .padding(.horizontal, NyxelSpacing.xl)
            .padding(.bottom, NyxelSpacing.xxl)
        }
        .onAppear { runBindingAnimation() }
    }

    private var header: some View {
        VStack(spacing: NyxelSpacing.sm) {
            ZStack {
                Circle()
                    .stroke(NyxelPalette.accent.opacity(0.4), style: StrokeStyle(lineWidth: 2, dash: [4, 8]))
                    .frame(width: 100, height: 100)
                    .rotationEffect(.degrees(Double(phase * 90)))
                    .animation(.easeInOut(duration: 1.0), value: phase)
                Image(systemName: bindingComplete ? "checkmark.shield.fill" : "lock.shield.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(bindingComplete ? NyxelPalette.success : NyxelPalette.accent)
                    .shadow(color: bindingComplete ? NyxelPalette.success : NyxelPalette.accent, radius: 16)
            }
            Text(bindingComplete ? "Dispositivo vinculado" : "Vinculando dispositivo")
                .font(NyxelType.title)
                .foregroundStyle(NyxelPalette.textPrimary)
            Text(bindingComplete
                 ? "Tu licencia queda atada a este iPhone"
                 : "Esto toma solo unos segundos")
                .font(NyxelType.subtitle)
                .foregroundStyle(NyxelPalette.textMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, NyxelSpacing.xl)
        }
    }

    private func stepRow(index i: Int) -> some View {
        let (icon, label) = steps[i]
        let done = i < phase
        let current = i == phase && !bindingComplete
        let color: Color = done ? NyxelPalette.success : (current ? NyxelPalette.accent : NyxelPalette.textMuted)

        return HStack(spacing: NyxelSpacing.md) {
            ZStack {
                Circle().fill(color.opacity(0.18)).frame(width: 36, height: 36)
                if current {
                    NyxelLoadingDots(color: NyxelPalette.accent).scaleEffect(0.6)
                } else {
                    Image(systemName: done ? "checkmark" : icon)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(color)
                }
            }
            Text(label)
                .font(NyxelType.body)
                .foregroundStyle(done ? NyxelPalette.textPrimary : color)
            Spacer()
        }
        .opacity(i <= phase ? 1.0 : 0.3)
    }

    private func runBindingAnimation() {
        let delays: [Double] = [0.8, 1.6, 2.4, 3.2]
        for (i, delay) in delays.enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                withAnimation(.easeInOut(duration: 0.3)) {
                    phase = i + 1
                }
                if i == delays.count - 1 {
                    withAnimation(.easeInOut(duration: 0.4).delay(0.2)) {
                        bindingComplete = true
                    }
                    UINotificationFeedbackGenerator().notificationOccurred(.success)
                }
            }
        }
    }
}
