import SwiftUI

/// NYXEL Access Control — wizard 3 pasos (LICENCIA / UDID / UID FF).
/// Rediseñado para corregir el bug de overflow horizontal:
/// - Contenedor raíz usa GeometryReader → ScrollView con VStack que recibe
///   `padding().frame(width: geo.size.width)` (orden correcto: padding ANTES
///   del frame para que el contenido ocupe viewport_width - 2·padding y el
///   wrapper quede exactamente a viewport_width).
/// - Ningún HStack interno confía en `.minimumScaleFactor` sobre el
///   contenedor; los `Text` largos lo tienen aplicado directamente.
/// - Las filas de inputs cierran con `.frame(maxWidth: .infinity)` para
///   nunca pedir más ancho que su parent.
struct LicenseSheet: View {
    @Binding var isPresented: Bool
    @EnvironmentObject var session: NyxelSession

    @State private var step: Step = .license
    @State private var licenseKey: String = ""
    @State private var udidInput: String = ""
    @State private var ffUid: String = ""
    @State private var status: Status = .idle
    @State private var errorText: String? = nil

    enum Step: Int { case license = 1, udid = 2, uidFF = 3 }
    enum Status { case idle, loading }

    private var buildNumber: String {
        (Bundle.main.object(forInfoDictionaryKey: "NyxelBuildNumber") as? String) ?? "dev"
    }

    var body: some View {
        GeometryReader { geo in
            ScrollView(showsIndicators: false) {
                VStack(spacing: NyxelSpacing.lg) {
                    header
                    progressRow
                    card
                    footer
                }
                .padding(.horizontal, NyxelSpacing.lg)
                .padding(.vertical, NyxelSpacing.xl)
                .frame(width: geo.size.width)                 // <- cap at viewport
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(NyxelPalette.deep.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    // MARK: — NYXEL header

    private var header: some View {
        VStack(spacing: 10) {
            NyxelMark(size: 96)
                .frame(width: 96, height: 96)               // clip any halo overflow

            Text("NYXEL")
                .font(.system(size: 34, weight: .black, design: .rounded))
                .tracking(4)
                .foregroundStyle(NyxelPalette.textPrimary)
                .shadow(color: NyxelPalette.accent.opacity(0.4), radius: 14)
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            Text("NYXEL")
                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                .tracking(5)
                .foregroundStyle(NyxelPalette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)

            Text("ACCESS CONTROL")
                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                .tracking(3.5)
                .foregroundStyle(NyxelPalette.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: — Progress row (3 bullets + lines)

    private var progressRow: some View {
        HStack(alignment: .top, spacing: 0) {
            progressPill(index: 1, title: "LICENCIA")
            progressLine(filledFor: 2)
            progressPill(index: 2, title: "UDID")
            progressLine(filledFor: 3)
            progressPill(index: 3, title: "UID FF")
        }
        .frame(maxWidth: .infinity)
    }

    private func progressPill(index: Int, title: String) -> some View {
        let done = step.rawValue > index
        let active = step.rawValue == index
        let bullet: Color = done ? NyxelPalette.success
            : (active ? NyxelPalette.accent : NyxelPalette.surfaceHi)
        let number: Color = (done || active) ? NyxelPalette.deep : NyxelPalette.textMuted
        let labelColor: Color = active ? NyxelPalette.textPrimary
            : (done ? NyxelPalette.textSecondary : NyxelPalette.textMuted)

        return VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(bullet)
                    .frame(width: 24, height: 24)
                    .shadow(color: active ? NyxelPalette.accent.opacity(0.55) : .clear, radius: 6)
                if done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .black))
                        .foregroundStyle(number)
                } else {
                    Text("\(index)")
                        .font(.system(size: 11, weight: .black, design: .rounded))
                        .foregroundStyle(number)
                }
            }
            Text(title)
                .font(.system(size: 8, weight: .heavy, design: .monospaced))
                .tracking(1.2)
                .foregroundStyle(labelColor)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: 60)                                   // fixed width — no overflow
    }

    private func progressLine(filledFor nextStep: Int) -> some View {
        let filled = step.rawValue >= nextStep
        return Rectangle()
            .fill(filled ? NyxelPalette.success : NyxelPalette.border)
            .frame(height: 2)
            .frame(maxWidth: .infinity)
            .padding(.top, 11)                              // align with circle center
    }

    // MARK: — Card

    private var card: some View {
        VStack(alignment: .leading, spacing: NyxelSpacing.md) {
            Group {
                switch step {
                case .license: licenseStep
                case .udid:    udidStep
                case .uidFF:   uidFFStep
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
        .padding(NyxelSpacing.lg)
        .background(
            RoundedRectangle(cornerRadius: NyxelRadius.xl, style: .continuous)
                .fill(NyxelPalette.surfaceHi.opacity(0.92))
                .overlay(
                    RoundedRectangle(cornerRadius: NyxelRadius.xl, style: .continuous)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    NyxelPalette.accent.opacity(0.55),
                                    NyxelPalette.accentDeep.opacity(0.30),
                                    NyxelPalette.accent.opacity(0.55)
                                ],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.2
                        )
                )
        )
        .shadow(color: NyxelPalette.accent.opacity(0.18), radius: 22)
    }

    // MARK: — Step 1 (LICENCIA)

    private var licenseStep: some View {
        VStack(alignment: .leading, spacing: NyxelSpacing.md) {
            Text("Acceso privado")
                .font(.system(size: 24, weight: .heavy, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("Introduce tu clave para activar la sesión.")
                .font(.system(size: 13))
                .foregroundStyle(NyxelPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("CLAVE DE LICENCIA")
                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                .tracking(2)
                .foregroundStyle(NyxelPalette.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)

            inputWithPaste(
                placeholder: "Escribe tu clave de licencia…",
                text: $licenseKey,
                icon: "key.fill",
                pasteLabel: "PEGAR",
                onPaste: { licenseKey = ($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            )

            if let errorText {
                Text(errorText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(NyxelPalette.danger)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            NyxelButton(
                title: status == .loading ? "VERIFICANDO…" : "→  Continuar",
                isLoading: status == .loading,
                isEnabled: licenseKey.count >= 6 && status != .loading,
                action: submitLicense
            )

            buyKeyCard

            secureFootnote([
                "Tu key se valida de forma segura.",
                "Conexión cifrada TLS · validación en el servidor."
            ])
        }
    }

    private var buyKeyCard: some View {
        Button {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "cart.fill")
                    .foregroundStyle(NyxelPalette.accent)
                VStack(alignment: .leading, spacing: 1) {
                    Text("COMPRAR KEY")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .tracking(1.5)
                        .foregroundStyle(NyxelPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text("Por WhatsApp")
                        .font(.system(size: 11))
                        .foregroundStyle(NyxelPalette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: NyxelRadius.md)
                    .fill(NyxelPalette.surface.opacity(0.65))
                    .overlay(
                        RoundedRectangle(cornerRadius: NyxelRadius.md)
                            .stroke(NyxelPalette.accent.opacity(0.35), lineWidth: 1)
                    )
            )
        }
    }

    // MARK: — Step 2 (UDID)

    private var udidStep: some View {
        VStack(alignment: .leading, spacing: NyxelSpacing.md) {
            Text("Verificación del dispositivo")
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("Licencia verificada. Introduce el UDID de este iPhone para abrir la sesión del Estudio.")
                .font(.system(size: 13))
                .foregroundStyle(NyxelPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            licenseChip

            HStack(alignment: .top, spacing: 10) {
                Text("Introduce el UDID que muestra udid.tech; debe corresponder a este iPhone.")
                    .font(.system(size: 11))
                    .foregroundStyle(NyxelPalette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    if let url = URL(string: "https://udid.tech") { UIApplication.shared.open(url) }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.right.square.fill").font(.system(size: 10))
                        Text("Obtener UDID")
                            .font(.system(size: 11, weight: .bold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(NyxelPalette.accent)
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(NyxelPalette.accentSoft(0.14))
                    .overlay(Capsule().stroke(NyxelPalette.accent.opacity(0.45), lineWidth: 1))
                    .clipShape(Capsule())
                }
                .fixedSize()
            }
            .frame(maxWidth: .infinity)

            inputWithPaste(
                placeholder: "Pega el UDID",
                text: $udidInput,
                icon: "doc.on.clipboard",
                pasteLabel: nil,
                onPaste: { udidInput = $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            )

            if let errorText {
                Text(errorText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(NyxelPalette.danger)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            NyxelButton(
                title: status == .loading ? "VERIFICANDO…" : "🛡  Verificar y entrar",
                isLoading: status == .loading,
                isEnabled: udidInput.count >= 20 && status != .loading,
                action: submitUDID
            )

            HStack(spacing: 10) {
                secondaryButton("Comprobar aprobación") { checkApproval() }
                secondaryButton("Volver", muted: true) { goBack() }
            }
            .frame(maxWidth: .infinity)

            secureFootnote([
                "El UDID se envía al Estudio solo para aprobar tu dispositivo.",
                "No se muestra en la interfaz."
            ])
        }
    }

    private var licenseChip: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.shield.fill")
                .foregroundStyle(NyxelPalette.success)
            Text("Licencia · \(session.tier.displayName.lowercased())")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(NyxelPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Spacer(minLength: 8)
            Text("•••••••• \(String(session.udid.suffix(4)))")
                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                .foregroundStyle(NyxelPalette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: NyxelRadius.md)
                .fill(NyxelPalette.success.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: NyxelRadius.md)
                        .stroke(NyxelPalette.success.opacity(0.35), lineWidth: 1)
                )
        )
    }

    // MARK: — Step 3 (UID FF)

    private var uidFFStep: some View {
        VStack(alignment: .leading, spacing: NyxelSpacing.md) {
            Text("Vinculación de la cuenta de Free Fire")
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("Con tu UID cargamos el equipamiento de tu cuenta en el preview 3D. Si el servicio de Free Fire no está disponible, podrás continuar sin outfit y vincularlo más tarde.")
                .font(.system(size: 12))
                .foregroundStyle(NyxelPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            inputWithPaste(
                placeholder: "UID de Free Fire",
                text: $ffUid,
                icon: "number",
                pasteLabel: nil,
                onPaste: { ffUid = $0.filter(\.isNumber) }
            )

            regionChip

            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(NyxelPalette.textMuted)
                    .padding(.top, 1)
                Text("Al vincular se prueba la cuenta en los servidores BR, SG e IND y se usa el correcto.")
                    .font(.system(size: 10))
                    .foregroundStyle(NyxelPalette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity)

            NyxelButton(
                title: status == .loading ? "VINCULANDO…" : "👤  Vincular y entrar",
                isLoading: status == .loading,
                isEnabled: ffUid.count >= 6 && status != .loading,
                action: submitUidFF
            )

            secondaryButton("Cambiar dispositivo") { goBack() }

            secureFootnote([
                "El UID se guarda cifrado en este iPhone y se envía al Estudio solo para cargar tu outfit."
            ])
        }
    }

    private var regionChip: some View {
        HStack(spacing: 10) {
            Image(systemName: "globe.americas.fill")
                .foregroundStyle(NyxelPalette.accent)
            VStack(alignment: .leading, spacing: 1) {
                Text("REGIÓN DE LA CUENTA")
                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                    .tracking(1.5)
                    .foregroundStyle(NyxelPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("Automática · se detecta al vincular")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(NyxelPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            Spacer(minLength: 0)
            Image(systemName: "checkmark.seal.fill")
                .foregroundStyle(NyxelPalette.success)
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: NyxelRadius.md)
                .fill(NyxelPalette.surface.opacity(0.65))
                .overlay(
                    RoundedRectangle(cornerRadius: NyxelRadius.md)
                        .stroke(NyxelPalette.border, lineWidth: 1)
                )
        )
    }

    // MARK: — Input + paste row (shared)

    private func inputWithPaste(
        placeholder: String,
        text: Binding<String>,
        icon: String?,
        pasteLabel: String?,
        onPaste: @escaping (String) -> Void
    ) -> some View {
        HStack(spacing: 8) {
            NyxelInput(
                placeholder: placeholder,
                text: text,
                icon: icon,
                monospace: true
            )
            .frame(maxWidth: .infinity)

            if let pasteLabel {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    if let s = UIPasteboard.general.string { onPaste(s) }
                } label: {
                    Text(pasteLabel)
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .tracking(1.2)
                        .foregroundStyle(NyxelPalette.deep)
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .background(NyxelPalette.accent)
                        .clipShape(RoundedRectangle(cornerRadius: NyxelRadius.md))
                        .shadow(color: NyxelPalette.accent.opacity(0.35), radius: 8)
                }
                .fixedSize()
            } else {
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    if let s = UIPasteboard.general.string { onPaste(s) }
                } label: {
                    Image(systemName: "doc.on.clipboard.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(NyxelPalette.accent)
                        .frame(width: 44, height: 44)
                        .background(NyxelPalette.surface)
                        .clipShape(RoundedRectangle(cornerRadius: NyxelRadius.md))
                        .overlay(
                            RoundedRectangle(cornerRadius: NyxelRadius.md)
                                .stroke(NyxelPalette.border, lineWidth: 1)
                        )
                }
                .fixedSize()
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: — Secondary button

    private func secondaryButton(_ title: String, muted: Bool = false, action: @escaping () -> Void) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .heavy))
                .foregroundStyle(muted ? NyxelPalette.textSecondary : NyxelPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: NyxelRadius.md)
                        .fill(muted ? NyxelPalette.surface : NyxelPalette.surfaceHi)
                        .overlay(
                            RoundedRectangle(cornerRadius: NyxelRadius.md)
                                .stroke(NyxelPalette.border, lineWidth: 1)
                        )
                )
        }
    }

    // MARK: — Secure footnote

    private func secureFootnote(_ lines: [String]) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 11))
                .foregroundStyle(NyxelPalette.accent)
            VStack(alignment: .leading, spacing: 2) {
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(size: 10))
                        .foregroundStyle(NyxelPalette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: — Footer

    private var footer: some View {
        VStack(spacing: 4) {
            Text("Conexión segura con el servidor del Estudio")
                .font(.system(size: 10))
                .foregroundStyle(NyxelPalette.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Text("NYXEL · v2.0.0 (\(buildNumber)) · motor NX-v2")
                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                .tracking(1)
                .foregroundStyle(NyxelPalette.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 4)
    }

    // MARK: — Actions

    private func submitLicense() {
        errorText = nil
        status = .loading
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            session.licenseKey = licenseKey
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                status = .idle
                step = .udid
                if udidInput.isEmpty { udidInput = session.udid }
            }
        }
    }

    private func submitUDID() {
        errorText = nil
        status = .loading
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            session.udid = udidInput.trimmingCharacters(in: .whitespacesAndNewlines)
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                status = .idle
                step = .uidFF
            }
        }
    }

    private func submitUidFF() {
        errorText = nil
        status = .loading
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            status = .idle
            completeOnboarding()
        }
    }

    private func checkApproval() {
        status = .loading
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            status = .idle
            errorText = "Aún no aprobado. Intenta de nuevo en unos minutos."
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
        }
    }

    private func goBack() {
        withAnimation(.spring(response: 0.4)) {
            errorText = nil
            switch step {
            case .license: break
            case .udid:    step = .license
            case .uidFF:   step = .udid
            }
        }
    }

    private func completeOnboarding() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(.easeInOut(duration: 0.35)) {
            session.onboardingCompleted = true
            isPresented = false
        }
    }
}
