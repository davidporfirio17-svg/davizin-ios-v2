import SwiftUI

/// Input estilizado con placeholder animado y focus glow azul.
struct NyxelInput: View {
    let placeholder: String
    @Binding var text: String
    var icon: String? = nil
    var isSecure: Bool = false
    var autocapitalize: Bool = false
    var monospace: Bool = false

    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: NyxelSpacing.md) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(focused ? NyxelPalette.accent : NyxelPalette.textMuted)
                    .animation(.easeInOut(duration: 0.2), value: focused)
            }
            Group {
                if isSecure {
                    SecureField(placeholder, text: $text)
                } else {
                    TextField(placeholder, text: $text)
                }
            }
            .font(monospace ? NyxelType.mono : NyxelType.body)
            .foregroundStyle(NyxelPalette.textPrimary)
            .textInputAutocapitalization(autocapitalize ? .characters : .never)
            .autocorrectionDisabled(true)
            .focused($focused)
            .frame(maxWidth: .infinity)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, NyxelSpacing.lg)
        .padding(.vertical, NyxelSpacing.md + 2)
        .background(
            RoundedRectangle(cornerRadius: NyxelRadius.md, style: .continuous)
                .fill(NyxelPalette.surfaceHi)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NyxelRadius.md, style: .continuous)
                .stroke(
                    focused ? NyxelPalette.accent : NyxelPalette.border,
                    lineWidth: focused ? 1.5 : 1
                )
        )
        .shadow(
            color: focused ? NyxelPalette.accent.opacity(0.25) : .clear,
            radius: 12
        )
        .animation(.easeInOut(duration: 0.2), value: focused)
    }
}

/// Dots animados de "cargando" para pantallas de espera.
struct NyxelLoadingDots: View {
    @State private var phase: Int = 0
    var color: Color = NyxelPalette.accent

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<3) { i in
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)
                    .opacity(phase == i ? 1.0 : 0.3)
                    .scaleEffect(phase == i ? 1.3 : 0.8)
            }
        }
        .onAppear {
            Timer.scheduledTimer(withTimeInterval: 0.33, repeats: true) { _ in
                withAnimation(.easeInOut(duration: 0.3)) {
                    phase = (phase + 1) % 3
                }
            }
        }
    }
}
