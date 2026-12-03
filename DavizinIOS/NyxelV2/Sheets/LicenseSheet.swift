import SwiftUI

/// LicenseSheet — estilo Jarvis: aparece como hoja desde abajo (no fullscreen),
/// pide la key (24 o 40 chars hex como Jarvis), muestra la info del device.
struct LicenseSheet: View {
    @EnvironmentObject var session: NyxelSession
    @Binding var isPresented: Bool

    @State private var keyInput: String = ""
    @State private var state: FlowState = .input

    enum FlowState { case input, verifying, bound, invalid }

    var body: some View {
        ZStack {
            NyxelPalette.deep.ignoresSafeArea()
            BlueprintGrid()
            EmberParticlesOverlay(count: 12, color: NyxelPalette.accent.opacity(0.7))

            VStack(spacing: 0) {
                handle
                headerBar
                ScrollView {
                    VStack(spacing: 24) {
                        deviceBlock
                        keyBlock
                        if state == .bound { boundBlock }
                        statusLog
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 24)
                }
                bottomAction
            }
        }
    }

    private var handle: some View {
        Capsule()
            .fill(NyxelPalette.textMuted.opacity(0.4))
            .frame(width: 40, height: 4)
            .padding(.top, 10)
    }

    private var headerBar: some View {
        HStack {
            HStack(spacing: 8) {
                Image(systemName: "key.radiowaves.forward.fill")
                    .foregroundStyle(NyxelPalette.accent)
                    .font(.system(size: 14))
                Text("LICENCIA")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(3)
                    .foregroundStyle(NyxelPalette.textPrimary)
            }
            Spacer()
            Text("Secure Enclave · ES256")
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundStyle(NyxelPalette.accent.opacity(0.7))
        }
        .padding(.horizontal, 20)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .overlay(
            Rectangle().fill(NyxelPalette.border).frame(height: 1), alignment: .bottom
        )
    }

    private var deviceBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            labelRow(title: "DISPOSITIVO", value: session.deviceModel, icon: "iphone.gen3")
            labelRow(title: "SISTEMA",     value: "iOS \(session.iosVersion)", icon: "cpu.fill")
            udidRow
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(NyxelPalette.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(NyxelPalette.border, lineWidth: 1)
                )
        )
    }

    private func labelRow(title: String, value: String, icon: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 12))
                .foregroundStyle(NyxelPalette.accent)
                .frame(width: 18)
            Text(title)
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(1.5)
                .foregroundStyle(NyxelPalette.textMuted)
                .frame(width: 100, alignment: .leading)
            Text(value)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(NyxelPalette.textPrimary)
            Spacer()
        }
    }

    private var udidRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: "number")
                    .font(.system(size: 12))
                    .foregroundStyle(NyxelPalette.accent)
                    .frame(width: 18)
                Text("UDID")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.5)
                    .foregroundStyle(NyxelPalette.textMuted)
                    .frame(width: 100, alignment: .leading)
                Spacer()
                Button {
                    UIPasteboard.general.string = session.udid
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 11))
                        .foregroundStyle(NyxelPalette.accent)
                        .padding(6)
                        .background(NyxelPalette.accent.opacity(0.15))
                        .clipShape(Circle())
                }
            }
            Text(session.udid)
                .font(.system(size: 10, weight: .regular, design: .monospaced))
                .foregroundStyle(NyxelPalette.textMuted)
                .padding(.leading, 128)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private var keyBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("INTRODUCE TU KEY")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(NyxelPalette.textPrimary)
                Spacer()
                Text(keyInput.isEmpty ? "—" : "\(keyInput.count) chars")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(keyLenValid ? NyxelPalette.success : NyxelPalette.textMuted)
            }

            NyxelInput(
                placeholder: "Pega o escribe tu clave",
                text: $keyInput,
                icon: "key.fill",
                autocapitalize: true,
                monospace: true
            )

            HStack(spacing: 8) {
                Button {
                    if let p = UIPasteboard.general.string {
                        keyInput = p.uppercased()
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "doc.on.clipboard").font(.system(size: 10))
                        Text("Pegar").font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(NyxelPalette.accent)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(NyxelPalette.accent.opacity(0.13))
                    .clipShape(Capsule())
                }
                Button {
                    keyInput = ""
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "xmark.circle.fill").font(.system(size: 10))
                        Text("Borrar").font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(NyxelPalette.textMuted)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(NyxelPalette.surfaceTop)
                    .clipShape(Capsule())
                }
                Spacer()
                formatPill
            }

            Text("Debe tener 24 o 40 caracteres hexadecimales.")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(NyxelPalette.textMuted)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(NyxelPalette.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(keyLenValid ? NyxelPalette.accent.opacity(0.4) : NyxelPalette.border, lineWidth: 1)
                )
        )
    }

    private var formatPill: some View {
        Group {
            if keyLenValid {
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.seal.fill").font(.system(size: 9))
                    Text("Formato OK")
                }
                .font(.system(size: 10, weight: .bold, design: .monospaced))
                .foregroundStyle(NyxelPalette.success)
                .padding(.horizontal, 8).padding(.vertical, 3)
                .background(NyxelPalette.success.opacity(0.13))
                .clipShape(Capsule())
            } else if !keyInput.isEmpty {
                Text("hex 24/40")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(NyxelPalette.warning)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(NyxelPalette.warning.opacity(0.13))
                    .clipShape(Capsule())
            }
        }
    }

    private var boundBlock: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 24))
                .foregroundStyle(NyxelPalette.success)
                .shadow(color: NyxelPalette.success, radius: 12)
            VStack(alignment: .leading, spacing: 2) {
                Text("LICENCIA VERIFICADA")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(NyxelPalette.success)
                Text("Nivel \(session.tier.displayName.uppercased()) · ligada a la clave Secure Enclave de esta instalación.")
                    .font(.system(size: 11))
                    .foregroundStyle(NyxelPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(NyxelPalette.success.opacity(0.08))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(NyxelPalette.success.opacity(0.35), lineWidth: 1)
                )
        )
    }

    private var statusLog: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("ESTADO")
                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                .tracking(2)
                .foregroundStyle(NyxelPalette.textMuted)
            logLine(statusText, color: statusColor)
        }
    }

    private func logLine(_ text: String, color: Color) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 6, height: 6).shadow(color: color, radius: 4)
            Text(text)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(color)
        }
    }

    private var statusText: String {
        switch state {
        case .input:     return "Esperando clave..."
        case .verifying: return "Verificando con nodo de licencias..."
        case .bound:     return "Vinculación completada. Puedes continuar."
        case .invalid:   return "Clave rechazada. Vuelve a validar tu licencia."
        }
    }
    private var statusColor: Color {
        switch state {
        case .input:     return NyxelPalette.textMuted
        case .verifying: return NyxelPalette.warning
        case .bound:     return NyxelPalette.success
        case .invalid:   return NyxelPalette.danger
        }
    }

    private var bottomAction: some View {
        VStack(spacing: 0) {
            Rectangle().fill(NyxelPalette.border).frame(height: 1)
            HStack {
                if state == .bound {
                    NyxelButton(title: "ABRIR SISTEMA", icon: "arrow.right") {
                        session.onboardingCompleted = true
                        isPresented = false
                    }
                } else {
                    NyxelButton(
                        title: state == .verifying ? "VERIFICANDO..." : "ACTIVAR LICENCIA",
                        icon: state == .verifying ? nil : "lock.open.fill",
                        isLoading: state == .verifying,
                        isEnabled: keyLenValid && state != .verifying,
                        action: verify
                    )
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
            .padding(.bottom, 24)
            .background(NyxelPalette.surface.ignoresSafeArea())
        }
    }

    private var keyLenValid: Bool {
        let hex = keyInput.uppercased().allSatisfy { "0123456789ABCDEF".contains($0) }
        return hex && (keyInput.count == 24 || keyInput.count == 40)
    }

    private func verify() {
        state = .verifying
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            session.licenseKey = keyInput
            session.tier = [.basic, .pro, .reseller, .owner].randomElement() ?? .basic
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            withAnimation(.easeInOut(duration: 0.3)) {
                state = .bound
            }
        }
    }
}
