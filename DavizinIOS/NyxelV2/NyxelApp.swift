import SwiftUI

// NyxelApp — wizard de 3 pasos (LICENCIA → UDID → UID FF).
// Un unico archivo. Sin modales. Sin GeometryReader. Sin .frame(width:).
// Padding horizontal SIEMPRE simetrico. maxWidth:.infinity en cada fila.

struct NyxelApp: View {
    enum Step: Int, CaseIterable {
        case license = 0
        case udid = 1
        case uidff = 2
        case home = 3

        var label: String {
            switch self {
            case .license: return "LICENCIA"
            case .udid:    return "UDID"
            case .uidff:   return "UID FF"
            case .home:    return "HOME"
            }
        }
        var number: String {
            switch self {
            case .license: return "1"
            case .udid:    return "2"
            case .uidff:   return "3"
            case .home:    return "4"
            }
        }
    }

    // Nyxel v2 es pura GUI de momento — arrancamos directo en .home y saltamos
    // el wizard (licencia / UDID / UID FF). Cuando armemos el motor real, esto
    // vuelve a .license.
    @State private var step: Step = .home
    @State private var license: String = ""
    @State private var udid: String = ""
    @State private var uidff: String = ""

    var body: some View {
        ZStack {
            NyxelPalette.deep.ignoresSafeArea()

            if step == .home {
                NyxelHome(onLogout: {
                    license = ""
                    udid = ""
                    uidff = ""
                    step = .license
                })
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 24) {
                        header
                        stepPills
                        currentCard
                        Spacer(minLength: 24)
                        footer
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 20)
                    .frame(maxWidth: .infinity)
                }
            }
        }
    }

    // MARK: Header

    private var header: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(NyxelPalette.accentSoft(0.14))
                    .frame(width: 72, height: 72)
                Circle()
                    .stroke(NyxelPalette.accent.opacity(0.6), lineWidth: 1)
                    .frame(width: 72, height: 72)
                Image(systemName: "square.stack.3d.up.fill")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(NyxelPalette.accent)
            }
            .shadow(color: NyxelPalette.accent.opacity(0.35), radius: 12, x: 0, y: 0)
            .frame(maxWidth: .infinity, alignment: .center)

            Text("NYXEL")
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .center)

            Text("NYXEL")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .tracking(6)
                .foregroundStyle(NyxelPalette.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .center)

            Text("ACCESS CONTROL")
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .tracking(4)
                .foregroundStyle(NyxelPalette.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    // MARK: Step pills

    private var stepPills: some View {
        HStack(spacing: 6) {
            pill(.license)
            connector(isDone: step.rawValue > Step.license.rawValue)
            pill(.udid)
            connector(isDone: step.rawValue > Step.udid.rawValue)
            pill(.uidff)
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private func pill(_ s: Step) -> some View {
        let isCurrent = (s == step)
        let isDone = (s.rawValue < step.rawValue)
        let dotFill: Color = isDone ? NyxelPalette.success
            : (isCurrent ? NyxelPalette.accent : Color.white.opacity(0.08))
        let dotStroke: Color = isDone ? NyxelPalette.success
            : (isCurrent ? NyxelPalette.accent : NyxelPalette.border)
        let labelColor: Color = isCurrent ? NyxelPalette.textPrimary
            : (isDone ? NyxelPalette.textSecondary : NyxelPalette.textMuted)

        return VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(dotFill)
                    .frame(width: 26, height: 26)
                Circle()
                    .stroke(dotStroke, lineWidth: 1)
                    .frame(width: 26, height: 26)
                if isDone {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Color.black)
                } else {
                    Text(s.number)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(isCurrent ? Color.black : NyxelPalette.textMuted)
                }
            }
            Text(s.label)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(labelColor)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
    }

    private func connector(isDone: Bool) -> some View {
        Rectangle()
            .fill(isDone ? NyxelPalette.success : NyxelPalette.border)
            .frame(height: 1)
            .frame(maxWidth: .infinity)
            .padding(.top, 6)
    }

    // MARK: Current card

    @ViewBuilder private var currentCard: some View {
        switch step {
        case .license: licenseCard
        case .udid:    udidCard
        case .uidff:   uidffCard
        case .home:    EmptyView()
        }
    }

    // MARK: License card

    private var licenseCard: some View {
        cardShell {
            Text("Acceso privado")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("Introduce tu clave para activar la sesion.")
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(NyxelPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("CLAVE DE LICENCIA")
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .tracking(1.6)
                .foregroundStyle(NyxelPalette.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)

            inputRow(
                icon: "key.fill",
                placeholder: "Escribe tu clave de licencia...",
                text: $license,
                trailing: AnyView(pasteButton(for: $license))
            )

            primaryButton(title: "Continuar", icon: "arrow.right") {
                if !license.isEmpty { step = .udid }
            }

            secondaryButton(title: "COMPRAR KEY  —  Por WhatsApp", icon: "cart.fill")

            VStack(spacing: 2) {
                HStack(spacing: 6) {
                    Image(systemName: "shield.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(NyxelPalette.accent)
                    Text("Tu key se valida de forma segura.")
                        .font(.system(size: 12))
                        .foregroundStyle(NyxelPalette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity, alignment: .center)

                Text("Conexion cifrada TLS  ·  validacion en el servidor")
                    .font(.system(size: 11))
                    .foregroundStyle(NyxelPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .padding(.top, 4)
        }
    }

    // MARK: UDID card

    private var udidCard: some View {
        cardShell {
            Text("Verificacion del dispositivo")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("Licencia verificada. Introduce el UDID de este iPhone para abrir la sesion del Estudio.")
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(NyxelPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            // Chip row: license badge + masked key
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "shield.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(NyxelPalette.success)
                    Text("Licencia  ·  semana")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(NyxelPalette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 999)
                        .fill(NyxelPalette.success.opacity(0.12))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 999)
                        .stroke(NyxelPalette.success.opacity(0.35), lineWidth: 1)
                )

                Spacer(minLength: 0)

                Text("••••••••1D30")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(NyxelPalette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, alignment: .center)

            // Helper + Obtener UDID
            HStack(spacing: 8) {
                Text("UDID DEL DISPOSITIVO")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(NyxelPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)

                Spacer(minLength: 0)

                HStack(spacing: 4) {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .bold))
                    Text("Obtener UDID")
                        .font(.system(size: 11, weight: .semibold))
                        .lineLimit(1)
                }
                .foregroundStyle(NyxelPalette.accent)
            }
            .frame(maxWidth: .infinity, alignment: .center)

            inputRow(
                icon: "doc.on.clipboard",
                placeholder: "Pega el UDID",
                text: $udid,
                trailing: AnyView(pasteButton(for: $udid))
            )

            primaryButton(title: "Verificar y entrar", icon: "shield.fill") {
                if !udid.isEmpty { step = .uidff }
            }

            HStack(spacing: 10) {
                borderedButton(title: "Comprobar aprobacion") { }
                borderedButton(title: "Volver") { step = .license }
            }
            .frame(maxWidth: .infinity, alignment: .center)

            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "shield.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(NyxelPalette.accent)
                    .padding(.top, 2)
                Text("El UDID se envia al Estudio solo para aprobar tu dispositivo. No se muestra en la interfaz.")
                    .font(.system(size: 12))
                    .foregroundStyle(NyxelPalette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
        }
    }

    // MARK: UID FF card

    private var uidffCard: some View {
        cardShell {
            Text("Vinculacion de la cuenta de Free Fire")
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("Introduce el UID de tu cuenta de Free Fire. Lo usamos para identificarte con el Estudio y cargar tu outfit en el servidor correcto.")
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(NyxelPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("UID DE FREE FIRE")
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .tracking(1.6)
                .foregroundStyle(NyxelPalette.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 4)

            inputRow(
                icon: "number",
                placeholder: "UID de Free Fire",
                text: $uidff,
                trailing: AnyView(pasteButton(for: $uidff))
            )

            // Region chip
            HStack(spacing: 10) {
                Image(systemName: "globe")
                    .font(.system(size: 13))
                    .foregroundStyle(NyxelPalette.accent)

                VStack(alignment: .leading, spacing: 2) {
                    Text("REGION DE LA CUENTA")
                        .font(.system(size: 9, weight: .semibold, design: .rounded))
                        .tracking(1.4)
                        .foregroundStyle(NyxelPalette.textMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text("Automatica  ·  se detecta al vincular")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(NyxelPalette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(NyxelPalette.success)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .center)
            .background(
                RoundedRectangle(cornerRadius: NyxelRadius.md)
                    .fill(NyxelPalette.surfaceHi)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NyxelRadius.md)
                    .stroke(NyxelPalette.border, lineWidth: 1)
            )

            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "info.circle")
                    .font(.system(size: 11))
                    .foregroundStyle(NyxelPalette.textMuted)
                    .padding(.top, 2)
                Text("Al vincular se prueba la cuenta en los servidores BR, SG e IND y se usa el correcto.")
                    .font(.system(size: 12))
                    .foregroundStyle(NyxelPalette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            primaryButton(title: "Vincular y entrar", icon: "person.fill") {
                if !uidff.isEmpty { step = .home }
            }

            secondaryButton(title: "Cambiar dispositivo", icon: nil) {
                step = .udid
            }

            HStack(alignment: .top, spacing: 6) {
                Image(systemName: "shield.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(NyxelPalette.accent)
                    .padding(.top, 2)
                Text("El UID se guarda cifrado en este iPhone y se envia al Estudio solo para cargar tu outfit.")
                    .font(.system(size: 12))
                    .foregroundStyle(NyxelPalette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 4)
        }
    }

    // MARK: Card shell

    @ViewBuilder
    private func cardShell<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            content()
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: NyxelRadius.lg)
                .fill(NyxelPalette.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NyxelRadius.lg)
                .stroke(NyxelPalette.border, lineWidth: 1)
        )
    }

    // MARK: Input row

    private func inputRow(icon: String, placeholder: String, text: Binding<String>, trailing: AnyView?) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(NyxelPalette.accent)

            TextField("", text: text, prompt: Text(placeholder).foregroundColor(NyxelPalette.textMuted))
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(NyxelPalette.textPrimary)
                .autocorrectionDisabled(true)
                .textInputAutocapitalization(.never)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let trailing = trailing {
                trailing
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .center)
        .background(
            RoundedRectangle(cornerRadius: NyxelRadius.md)
                .fill(NyxelPalette.surfaceHi)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NyxelRadius.md)
                .stroke(NyxelPalette.border, lineWidth: 1)
        )
    }

    private func pasteButton(for binding: Binding<String>) -> some View {
        Button {
            if let s = UIPasteboard.general.string {
                binding.wrappedValue = s
            }
        } label: {
            Text("PEGAR")
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .tracking(1)
                .foregroundStyle(NyxelPalette.accent)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 999)
                        .fill(NyxelPalette.accentSoft(0.14))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 999)
                        .stroke(NyxelPalette.accent.opacity(0.5), lineWidth: 1)
                )
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .buttonStyle(.plain)
    }

    // MARK: Buttons

    private func primaryButton(title: String, icon: String?, action: @escaping () -> Void = {}) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .bold))
                }
                Text(title)
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .foregroundStyle(Color.black)
            .frame(maxWidth: .infinity, alignment: .center)
            .frame(height: 54)
            .background(
                RoundedRectangle(cornerRadius: NyxelRadius.md)
                    .fill(NyxelPalette.accent)
            )
            .shadow(color: NyxelPalette.accent.opacity(0.35), radius: 10, x: 0, y: 0)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private func secondaryButton(title: String, icon: String?, action: @escaping () -> Void = {}) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let icon = icon {
                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .bold))
                }
                Text(title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .tracking(0.6)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .foregroundStyle(NyxelPalette.accent)
            .frame(maxWidth: .infinity, alignment: .center)
            .frame(height: 48)
            .background(
                RoundedRectangle(cornerRadius: NyxelRadius.md)
                    .fill(NyxelPalette.accentSoft(0.08))
            )
            .overlay(
                RoundedRectangle(cornerRadius: NyxelRadius.md)
                    .stroke(NyxelPalette.accent.opacity(0.55), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private func borderedButton(title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(NyxelPalette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, alignment: .center)
                .frame(height: 42)
                .background(
                    RoundedRectangle(cornerRadius: NyxelRadius.md)
                        .fill(NyxelPalette.surfaceHi)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: NyxelRadius.md)
                        .stroke(NyxelPalette.border, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
    }

    // MARK: Footer

    private var footer: some View {
        VStack(spacing: 4) {
            Text("Conexion segura con el servidor del Estudio")
                .font(.system(size: 11))
                .foregroundStyle(NyxelPalette.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, alignment: .center)

            Text("NYXEL  ·  v2.0.0 (\(buildNumber))  ·  motor NX-v2")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(NyxelPalette.textDisabled)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private var buildNumber: String {
        (Bundle.main.object(forInfoDictionaryKey: "NyxelBuildNumber") as? String) ?? "dev"
    }
}
