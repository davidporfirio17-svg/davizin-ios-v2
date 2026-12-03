import SwiftUI

struct LicenseView: View {
    let onNext: () -> Void
    @EnvironmentObject var session: NyxelSession
    @State private var keyInput: String = ""
    @State private var isValidating: Bool = false
    @State private var validationState: ValidationState = .idle

    enum ValidationState {
        case idle, validating, valid, invalid
    }

    var body: some View {
        ScrollView {
            VStack(spacing: NyxelSpacing.xl) {
                header

                GlassCard {
                    VStack(spacing: NyxelSpacing.lg) {
                        VStack(alignment: .leading, spacing: NyxelSpacing.sm) {
                            Text("Clave de licencia")
                                .font(NyxelType.sectionTitle)
                                .foregroundStyle(NyxelPalette.textPrimary)
                            Text("Introduce la clave que recibiste al comprar")
                                .font(NyxelType.caption)
                                .foregroundStyle(NyxelPalette.textSecondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        NyxelInput(
                            placeholder: "NYX-XXXX-XXXX-XXXX",
                            text: $keyInput,
                            icon: "key.fill",
                            autocapitalize: true,
                            monospace: true
                        )

                        HStack(spacing: NyxelSpacing.sm) {
                            Button {
                                if let paste = UIPasteboard.general.string {
                                    keyInput = paste.uppercased()
                                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                                }
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "doc.on.clipboard")
                                    Text("Pegar")
                                }
                                .font(NyxelType.caption)
                                .foregroundStyle(NyxelPalette.accent)
                                .padding(.horizontal, NyxelSpacing.md)
                                .padding(.vertical, 6)
                                .background(NyxelPalette.accent.opacity(0.12))
                                .clipShape(Capsule())
                            }

                            Button {
                                keyInput = ""
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "trash")
                                    Text("Borrar")
                                }
                                .font(NyxelType.caption)
                                .foregroundStyle(NyxelPalette.textMuted)
                                .padding(.horizontal, NyxelSpacing.md)
                                .padding(.vertical, 6)
                                .background(NyxelPalette.surfaceTop)
                                .clipShape(Capsule())
                            }

                            Spacer()

                            statusBadge
                        }
                    }
                }
                .padding(.horizontal, NyxelSpacing.xl)

                GlassCard(borderGlow: false) {
                    VStack(alignment: .leading, spacing: NyxelSpacing.sm) {
                        Label("¿No tienes clave?", systemImage: "questionmark.circle.fill")
                            .font(NyxelType.bodyBold)
                            .foregroundStyle(NyxelPalette.accent)
                        Text("Contacta a tu vendedor o abre el bot de Telegram oficial para adquirir una.")
                            .font(NyxelType.caption)
                            .foregroundStyle(NyxelPalette.textSecondary)
                        Button {
                            // Luego abrimos Telegram
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "paperplane.fill")
                                Text("Abrir bot de Telegram")
                                Image(systemName: "arrow.up.right")
                            }
                            .font(NyxelType.caption)
                            .foregroundStyle(NyxelPalette.accent)
                        }
                        .padding(.top, 4)
                    }
                }
                .padding(.horizontal, NyxelSpacing.xl)

                NyxelButton(
                    title: isValidating ? "Validando..." : "Validar y continuar",
                    icon: isValidating ? nil : "arrow.right",
                    isLoading: isValidating,
                    isEnabled: keyInput.count >= 10 && !isValidating
                ) { validate() }
                .padding(.horizontal, NyxelSpacing.xl)
                .padding(.bottom, NyxelSpacing.xxl)
            }
            .padding(.top, NyxelSpacing.xl)
        }
    }

    private var header: some View {
        VStack(spacing: NyxelSpacing.sm) {
            Image(systemName: "key.horizontal.fill")
                .font(.system(size: 44))
                .foregroundStyle(NyxelPalette.accent)
                .shadow(color: NyxelPalette.accent, radius: 16)
                .padding(.bottom, NyxelSpacing.sm)
            Text("Activa tu licencia")
                .font(NyxelType.title)
                .foregroundStyle(NyxelPalette.textPrimary)
            Text("Necesitas una clave válida para continuar")
                .font(NyxelType.subtitle)
                .foregroundStyle(NyxelPalette.textMuted)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, NyxelSpacing.xl)
    }

    @ViewBuilder private var statusBadge: some View {
        switch validationState {
        case .idle:
            EmptyView()
        case .validating:
            NyxelPill(text: "Validando", icon: "hourglass", color: NyxelPalette.warning)
        case .valid:
            NyxelPill(text: "Válida", icon: "checkmark.circle.fill", color: NyxelPalette.success)
        case .invalid:
            NyxelPill(text: "Inválida", icon: "xmark.circle.fill", color: NyxelPalette.danger)
        }
    }

    private func validate() {
        isValidating = true
        validationState = .validating
        // Mock: valida después de 1.5s. Cualquier key >=10 chars pasa.
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            isValidating = false
            if keyInput.count >= 10 {
                validationState = .valid
                session.licenseKey = keyInput
                session.tier = randomTier()
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { onNext() }
            } else {
                validationState = .invalid
            }
        }
    }

    private func randomTier() -> NyxelSession.Tier {
        [.basic, .pro, .reseller, .owner].randomElement() ?? .basic
    }
}
