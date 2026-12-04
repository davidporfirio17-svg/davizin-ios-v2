import SwiftUI

/// OnboardingView — flujo 3-pasos estilo Jarvis Access Control.
///   Paso 1: LICENCIA       (key del Estudio)
///   Paso 2: UDID           (verificación del dispositivo)
///   Paso 3: UID FF         (vinculación de cuenta Free Fire — opcional)
///
/// Full-screen (NO sheet). Se monta encima de MainView hasta completar los 3 pasos.
/// Estética fiel a Jarvis: stepper arriba, wordmark "NYX" blanco + "EL" azul,
/// subtítulo tracked, card con borde glow, footer con "Conexión segura...".
struct LicenseSheet: View {
    @Binding var isPresented: Bool
    @EnvironmentObject var session: NyxelSession

    @State private var step: Step = .license
    @State private var licenseKey: String = ""
    @State private var udidInput: String = ""
    @State private var ffUid: String = ""
    @State private var region: Region = .automatic
    @State private var status: Status = .idle
    @State private var errorText: String? = nil

    enum Step: Int { case license = 1, udid = 2, uidFF = 3 }
    enum Status { case idle, loading, ok }
    enum Region: String, CaseIterable, Identifiable {
        case automatic = "Automática · se detecta al vincular"
        case latam = "LATAM"
        case br = "BR"
        case sac = "SAC"
        case eu = "EU"
        case na = "NA"
        case ind = "IND"
        var id: String { rawValue }
        var short: String {
            switch self {
            case .automatic: return "AUTO"
            default: return rawValue
            }
        }
    }

    var body: some View {
        ZStack {
            // AppBackground vive a nivel app; aquí solo un glow extra arriba
            // que resalta el logo del wizard.
            RadialGradient(
                colors: [NyxelPalette.accent.opacity(0.22), .clear],
                center: .init(x: 0.5, y: 0.22),
                startRadius: 10, endRadius: 360
            )
            .ignoresSafeArea()

            // Fix definitivo overflow (bueno esta vez): el VStack dentro del
            // ScrollView hereda el ancho del parent cuando le forzamos
            // .frame(maxWidth: .infinity). Y lo IMPORTANTE: los paddings van
            // ANTES que .frame, no después, para que no empujen el contenido
            // fuera del frame. GeometryReader no hace falta.
            // Safety-net: contenedor con ancho EXACTO del screen + .clipped()
            // garantiza que nada pueda renderizarse fuera horizontalmente,
            // aunque algún hijo intente reclamar más ancho.
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 18) {
                        logoAndWordmark
                            .padding(.top, 20)
                            .padding(.horizontal, 24)

                        mainCard
                            .padding(.horizontal, 18)

                        footer
                            .padding(.top, 8)
                            .padding(.bottom, 24)
                            .padding(.horizontal, 24)
                    }
                    .frame(width: geo.size.width)
                }
                .scrollIndicators(.hidden)
                .frame(width: geo.size.width)
                .clipped()
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: — Logo + wordmark (idéntico espíritu al JARVIS)

    private var logoAndWordmark: some View {
        VStack(spacing: 10) {
            NyxelMark(size: 108)

            HStack(spacing: 0) {
                Text("NYX")
                    .font(.system(size: 42, weight: .black, design: .rounded))
                    .foregroundStyle(NyxelPalette.textPrimary)
                Text("EL")
                    .font(.system(size: 42, weight: .black, design: .rounded))
                    .foregroundStyle(NyxelPalette.accent)
            }
            .shadow(color: NyxelPalette.accent.opacity(0.35), radius: 14)
            .minimumScaleFactor(0.7)
            .lineLimit(1)

            VStack(spacing: 4) {
                Text("NYXEL")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(6)
                    .foregroundStyle(NyxelPalette.textSecondary)
                Text("ACCESS CONTROL")
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .tracking(4)
                    .foregroundStyle(NyxelPalette.accent)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: — Card con stepper + contenido del paso actual

    private var mainCard: some View {
        VStack(spacing: 20) {
            stepper
            stepContent
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
        .padding(18)
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(NyxelPalette.surface.opacity(0.92))
                .overlay(
                    RoundedRectangle(cornerRadius: 22)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    NyxelPalette.accent.opacity(0.55),
                                    NyxelPalette.accentDeep.opacity(0.35),
                                    NyxelPalette.accent.opacity(0.55)
                                ],
                                startPoint: .topLeading, endPoint: .bottomTrailing
                            ),
                            lineWidth: 1.2
                        )
                )
        )
        .shadow(color: NyxelPalette.accent.opacity(0.22), radius: 26)
    }

    // MARK: — Stepper (3 círculos + líneas conectoras)

    private var stepper: some View {
        HStack(spacing: 6) {
            stepBullet(index: 1, label: "LICENCIA")
            connector(filledFor: 2)
            stepBullet(index: 2, label: "UDID")
            connector(filledFor: 3)
            stepBullet(index: 3, label: "UID FF")
        }
        .frame(maxWidth: .infinity)
    }

    private func stepBullet(index: Int, label: String) -> some View {
        let done = step.rawValue > index
        let active = step.rawValue == index
        return HStack(spacing: 5) {
            ZStack {
                Circle()
                    .fill(done ? NyxelPalette.success : (active ? NyxelPalette.accent : NyxelPalette.surfaceHi))
                    .frame(width: 22, height: 22)
                if done {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .black))
                        .foregroundStyle(NyxelPalette.deep)
                } else {
                    Text("\(index)")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .foregroundStyle(active ? NyxelPalette.deep : NyxelPalette.textMuted)
                }
            }
            .shadow(color: active ? NyxelPalette.accent.opacity(0.6) : .clear, radius: 6)

            Text(label)
                .font(.system(size: 8, weight: .heavy, design: .monospaced))
                .tracking(1)
                .foregroundStyle(
                    active ? NyxelPalette.textPrimary :
                    (done ? NyxelPalette.textSecondary : NyxelPalette.textMuted)
                )
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
    }

    private func connector(filledFor nextStep: Int) -> some View {
        Rectangle()
            .fill(step.rawValue >= nextStep ? NyxelPalette.success : NyxelPalette.border)
            .frame(height: 2)
            .frame(maxWidth: .infinity)
    }

    // MARK: — Contenido variable por paso

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .license: licenseStep
        case .udid:    udidStep
        case .uidFF:   uidFFStep
        }
    }

    // MARK: Paso 1 — LICENCIA

    private var licenseStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Acceso privado")
                .font(.system(size: 26, weight: .heavy, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
            Text("Introduce tu clave para activar la sesión.")
                .font(.system(size: 14))
                .foregroundStyle(NyxelPalette.textSecondary)

            Text("CLAVE DE LICENCIA")
                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                .tracking(2.5)
                .foregroundStyle(NyxelPalette.textMuted)
                .padding(.top, 4)

            HStack(spacing: 8) {
                NyxelInput(
                    placeholder: "Escribe tu clave de licencia…",
                    text: $licenseKey,
                    icon: "key.fill",
                    monospace: true
                )
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    if let s = UIPasteboard.general.string {
                        licenseKey = s.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                } label: {
                    Text("PEGAR")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .tracking(1.5)
                        .foregroundStyle(NyxelPalette.deep)
                        .padding(.horizontal, 14).padding(.vertical, 14)
                        .background(NyxelPalette.accent)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .shadow(color: NyxelPalette.accent.opacity(0.4), radius: 10)
                }
            }

            if let errorText {
                Text(errorText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(NyxelPalette.danger)
            }

            NyxelButton(
                title: status == .loading ? "VERIFICANDO…" : "→  CONTINUAR",
                isLoading: status == .loading,
                isEnabled: licenseKey.count >= 6 && status != .loading,
                action: submitLicense
            )

            Button {
                // Puro adorno — abriría WhatsApp cuando el Estudio esté listo
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "cart.fill")
                        .foregroundStyle(NyxelPalette.accent)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("COMPRAR KEY")
                            .font(.system(size: 11, weight: .heavy, design: .monospaced))
                            .tracking(2)
                            .foregroundStyle(NyxelPalette.textPrimary)
                        Text("Por WhatsApp")
                            .font(.system(size: 11))
                            .foregroundStyle(NyxelPalette.textSecondary)
                    }
                    Spacer()
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(NyxelPalette.surfaceHi.opacity(0.7))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(NyxelPalette.accent.opacity(0.3), lineWidth: 1)
                        )
                )
            }

            secureFootnote("Tu key se valida de forma segura.\nConexión cifrada TLS · validación en el servidor.")
        }
    }

    // MARK: Paso 2 — UDID

    private var udidStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Verificación del dispositivo")
                .font(.system(size: 24, weight: .heavy, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
            Text("Licencia verificada. Introduce el UDID de este iPhone para abrir la sesión del Estudio.")
                .font(.system(size: 13))
                .foregroundStyle(NyxelPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundStyle(NyxelPalette.success)
                    Text("Licencia · \(session.tier.displayName.lowercased())")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(NyxelPalette.textPrimary)
                }
                Spacer()
                Text("•••••• \(String(session.udid.suffix(4)))")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .foregroundStyle(NyxelPalette.textSecondary)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(NyxelPalette.success.opacity(0.08))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(NyxelPalette.success.opacity(0.4), lineWidth: 1)
                    )
            )

            HStack(alignment: .top, spacing: 10) {
                Text("Introduce el UDID que muestra udid.tech; debe corresponder a este iPhone.")
                    .font(.system(size: 11))
                    .foregroundStyle(NyxelPalette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    if let url = URL(string: "https://udid.tech") { UIApplication.shared.open(url) }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.up.right.square.fill").font(.system(size: 10))
                        Text("Obtener UDID").font(.system(size: 11, weight: .bold))
                    }
                    .foregroundStyle(NyxelPalette.accent)
                    .padding(.horizontal, 10).padding(.vertical, 7)
                    .background(NyxelPalette.accentSoft(0.14))
                    .overlay(Capsule().stroke(NyxelPalette.accent.opacity(0.45), lineWidth: 1))
                    .clipShape(Capsule())
                }
            }

            HStack(spacing: 8) {
                NyxelInput(
                    placeholder: "Pega el UDID",
                    text: $udidInput,
                    icon: nil,
                    monospace: true
                )
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    if let s = UIPasteboard.general.string {
                        udidInput = s.trimmingCharacters(in: .whitespacesAndNewlines)
                    }
                } label: {
                    Image(systemName: "doc.on.clipboard.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(NyxelPalette.accent)
                        .frame(width: 44, height: 44)
                        .background(NyxelPalette.surfaceHi)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(NyxelPalette.border, lineWidth: 1))
                }
            }

            if let errorText {
                Text(errorText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(NyxelPalette.danger)
            }

            NyxelButton(
                title: status == .loading ? "VERIFICANDO…" : "✓  Verificar y entrar",
                isLoading: status == .loading,
                isEnabled: udidInput.count >= 20 && status != .loading,
                action: submitUDID
            )

            HStack(spacing: 10) {
                Button { checkApproval() } label: {
                    Text("Comprobar aprobación")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(NyxelPalette.textPrimary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 12).fill(NyxelPalette.surfaceHi))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(NyxelPalette.border, lineWidth: 1))
                }
                Button { goBack() } label: {
                    Text("Volver")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(NyxelPalette.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 12).fill(NyxelPalette.surface))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(NyxelPalette.border, lineWidth: 1))
                }
            }

            secureFootnote("El UDID se envía al Estudio solo para aprobar tu dispositivo. No se muestra en la interfaz.")
        }
    }

    // MARK: Paso 3 — UID FF

    private var uidFFStep: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Vinculación de la cuenta de Free Fire")
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text("Con tu UID cargamos el equipamiento de tu cuenta en el preview 3D. Si el servicio de Free Fire no está disponible, podrás continuar sin outfit y vincularlo más tarde.")
                .font(.system(size: 12))
                .foregroundStyle(NyxelPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 8) {
                NyxelInput(
                    placeholder: "UID de Free Fire",
                    text: $ffUid,
                    icon: "number",
                    monospace: true
                )
                Button {
                    if let s = UIPasteboard.general.string {
                        ffUid = s.filter(\.isNumber)
                    }
                } label: {
                    Image(systemName: "doc.on.clipboard.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(NyxelPalette.accent)
                        .frame(width: 44, height: 44)
                        .background(NyxelPalette.surfaceHi)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(NyxelPalette.border, lineWidth: 1))
                }
            }

            Menu {
                ForEach(Region.allCases) { r in
                    Button(r.rawValue) { region = r }
                }
            } label: {
                HStack {
                    Image(systemName: "globe.americas.fill")
                        .foregroundStyle(NyxelPalette.accent)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("REGIÓN DE LA CUENTA")
                            .font(.system(size: 9, weight: .heavy, design: .monospaced))
                            .tracking(1.5)
                            .foregroundStyle(NyxelPalette.textMuted)
                        Text(region.rawValue)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(NyxelPalette.textPrimary)
                    }
                    Spacer()
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundStyle(NyxelPalette.accent)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(NyxelPalette.surfaceHi))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(NyxelPalette.border, lineWidth: 1))
            }

            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 10))
                    .foregroundStyle(NyxelPalette.textMuted)
                Text("Al vincular se prueba la cuenta en los servidores BR, SG e IND y se usa el correcto.")
                    .font(.system(size: 10))
                    .foregroundStyle(NyxelPalette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }

            NyxelButton(
                title: status == .loading ? "VINCULANDO…" : "👤  Vincular y entrar",
                isLoading: status == .loading,
                isEnabled: ffUid.count >= 6 && status != .loading,
                action: submitUidFF
            )

            Button { skipFF() } label: {
                Text("Continuar sin outfit")
                    .font(.system(size: 12, weight: .heavy))
                    .foregroundStyle(NyxelPalette.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: 12).fill(NyxelPalette.surface))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(NyxelPalette.border, lineWidth: 1))
            }

            Button { goBack() } label: {
                Text("Cambiar dispositivo")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(NyxelPalette.textMuted)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 4)
            }

            secureFootnote("El UID se guarda cifrado en este iPhone y se envía al Estudio solo para cargar tu outfit.")
        }
    }

    // MARK: — Footer

    private var footer: some View {
        VStack(spacing: 3) {
            Text("Conexión segura con el servidor del Estudio")
                .font(.system(size: 10))
                .foregroundStyle(NyxelPalette.textMuted)
            HStack(spacing: 6) {
                Text("NYXEL").tracking(2)
                Text("·")
                Text("v2.0.0 (\(Bundle.main.object(forInfoDictionaryKey: "NyxelBuildNumber") as? String ?? "dev"))")
                Text("·")
                Text("motor NX-v2")
                    .foregroundStyle(NyxelPalette.accent.opacity(0.7))
            }
            .font(.system(size: 9, weight: .heavy, design: .monospaced))
            .foregroundStyle(NyxelPalette.textMuted)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .padding(.horizontal, 12)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: — helpers

    private func secureFootnote(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 11))
                .foregroundStyle(NyxelPalette.success)
            Text(text)
                .font(.system(size: 10))
                .foregroundStyle(NyxelPalette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }

    // MARK: — Actions (mock — enganchará al Worker nuevo)

    private func submitLicense() {
        errorText = nil
        status = .loading
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            // mock: reconoce hex 24 o 40 chars
            let k = licenseKey.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let hex = k.allSatisfy { "0123456789abcdef".contains($0) }
            guard hex, (k.count == 24 || k.count == 40) else {
                status = .idle
                errorText = "Clave inválida. Debe ser hex 24 o 40 caracteres."
                UINotificationFeedbackGenerator().notificationOccurred(.error)
                return
            }
            session.licenseKey = k
            session.tier = (k.count == 40) ? .owner : .pro
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                status = .idle
                step = .udid
                udidInput = session.udid // precargamos; el usuario puede sobreescribir
            }
        }
    }

    private func submitUDID() {
        errorText = nil
        status = .loading
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            let u = udidInput.trimmingCharacters(in: .whitespacesAndNewlines)
            guard u.count >= 20 else {
                status = .idle
                errorText = "UDID inválido."
                UINotificationFeedbackGenerator().notificationOccurred(.error)
                return
            }
            session.udid = u
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) {
                status = .idle
                step = .uidFF
            }
        }
    }

    private func checkApproval() {
        status = .loading
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            status = .idle
            UINotificationFeedbackGenerator().notificationOccurred(.warning)
            errorText = "Aún no aprobado. Intenta de nuevo en unos minutos."
        }
    }

    private func submitUidFF() {
        errorText = nil
        status = .loading
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
            status = .idle
            completeOnboarding()
        }
    }

    private func skipFF() {
        completeOnboarding()
    }

    private func completeOnboarding() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(.easeInOut(duration: 0.4)) {
            session.onboardingCompleted = true
            isPresented = false
        }
    }

    private func goBack() {
        withAnimation(.spring(response: 0.4)) {
            errorText = nil
            switch step {
            case .license: break
            case .udid:  step = .license
            case .uidFF: step = .udid
            }
        }
    }
}
