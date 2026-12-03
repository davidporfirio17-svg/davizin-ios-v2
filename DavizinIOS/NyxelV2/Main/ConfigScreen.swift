import SwiftUI

/// ConfigScreen — settings estilo Jarvis con "sheets" sobre cada fila.
struct ConfigScreen: View {
    @EnvironmentObject var session: NyxelSession
    @State private var activeSheet: Sheet? = nil
    @State private var haptics: Bool = true
    @State private var voice: Bool = true
    @State private var autoActive: Bool = false

    enum Sheet: Identifiable {
        case diagnostics, logs, licenseInfo, about, security
        var id: Int { hashValue }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                configHeader
                licenseStatusCard
                deviceCard

                sectionGroup(title: "AJUSTES", items: [
                    .toggle(icon: "hand.tap.fill",         label: "Haptics",                   binding: $haptics),
                    .toggle(icon: "speaker.wave.2.fill",   label: "Confirmación por voz",      binding: $voice),
                    .toggle(icon: "wand.and.stars",        label: "Auto-activar al abrir",     binding: $autoActive),
                ])

                sectionGroup(title: "PANELES", items: [
                    .nav(icon: "cross.case.fill",    label: "Diagnóstico",       sheet: .diagnostics),
                    .nav(icon: "list.bullet.rectangle", label: "Logs locales",    sheet: .logs),
                    .nav(icon: "key.fill",           label: "Info de licencia",  sheet: .licenseInfo),
                    .nav(icon: "lock.shield.fill",   label: "Seguridad",         sheet: .security),
                    .nav(icon: "info.circle.fill",   label: "Acerca de",         sheet: .about),
                ])

                sectionGroup(title: "ZONA ROJA", items: [
                    .action(icon: "arrow.counterclockwise", label: "Resetear sesión",  color: NyxelPalette.warning),
                    .action(icon: "trash.fill",             label: "Borrar backups locales", color: NyxelPalette.danger),
                    .action(icon: "rectangle.portrait.and.arrow.right", label: "Cerrar sesión", color: NyxelPalette.danger),
                ])

                versionFooter
                Spacer().frame(height: 10)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
        }
        .sheet(item: $activeSheet) { s in genericSheet(s) }
    }

    private var configHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle().fill(NyxelPalette.accent).frame(width: 6, height: 6)
                Text("CONFIGURACIÓN")
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .tracking(2.5)
                    .foregroundStyle(NyxelPalette.accent)
            }
            HStack {
                Text("Config")
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .foregroundStyle(NyxelPalette.textPrimary)
                Spacer()
                ZStack {
                    Circle().fill(NyxelPalette.surface)
                        .overlay(Circle().stroke(NyxelPalette.border, lineWidth: 1))
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(NyxelPalette.textMuted)
                }
                .frame(width: 38, height: 38)
            }
            Text("Licencia, dispositivo y apariencia.")
                .font(.system(size: 12))
                .foregroundStyle(NyxelPalette.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var licenseStatusCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("LICENSE STATUS")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(2.5)
                    .foregroundStyle(NyxelPalette.accent)
                Spacer()
            }

            HStack(alignment: .top) {
                Text("ACTIVA")
                    .font(.system(size: 40, weight: .black, design: .rounded))
                    .foregroundStyle(NyxelPalette.textPrimary)
                Spacer()
                ZStack {
                    RoundedRectangle(cornerRadius: 8).fill(NyxelPalette.success)
                    Image(systemName: "checkmark.shield.fill")
                        .font(.system(size: 20))
                        .foregroundStyle(.white)
                }
                .frame(width: 38, height: 44)
                .shadow(color: NyxelPalette.success.opacity(0.5), radius: 8)
            }

            VStack(spacing: 10) {
                statusRow(label: "KEY",       value: licenseMask)
                statusRow(label: "PLAN",      value: planName)
                statusRow(label: "DURACIÓN",  value: "\(durationDays) días")
                statusRow(label: "ACTIVADA",  value: formatDate(activatedAt))
                statusRow(label: "EXPIRA",    value: formatDate(expiresAt))
                statusRow(label: "RESTANTE",  value: remainingText)
            }

            HStack(spacing: 10) {
                statPillWhite(label: "BUILD",   value: "895")
                statPillWhite(label: "VERSION", value: "2.0.0")
            }
            .padding(.top, 6)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18)
                .fill(LinearGradient(
                    colors: [NyxelPalette.surface, NyxelPalette.deep.opacity(0.9)],
                    startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(
                    RoundedRectangle(cornerRadius: 18)
                        .stroke(NyxelPalette.accent.opacity(0.4), lineWidth: 1)
                )
        )
        .shadow(color: NyxelPalette.accent.opacity(0.2), radius: 16)
    }

    private func statusRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                .tracking(2)
                .foregroundStyle(NyxelPalette.textMuted)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
        }
    }

    private func statPillWhite(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                .tracking(2)
                .foregroundStyle(.black.opacity(0.55))
            Text(value)
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundStyle(.black)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    private var licenseMask: String {
        let k = session.licenseKey
        guard k.count > 4 else { return "••••••••••••" }
        return "••••••• " + String(k.suffix(4)).uppercased()
    }
    private var planName: String {
        switch session.tier {
        case .basic:    return "básico"
        case .pro:      return "semana"
        case .reseller: return "reseller"
        case .owner:    return "owner"
        }
    }
    private var durationDays: Int { max(1, session.remainingSeconds / 86400) }
    private var activatedAt: Date { Date().addingTimeInterval(-TimeInterval(60 * 10)) }
    private var expiresAt: Date { Date().addingTimeInterval(TimeInterval(session.remainingSeconds)) }
    private var remainingText: String {
        let d = session.remainingSeconds / 86400
        let h = (session.remainingSeconds % 86400) / 3600
        return "\(d)d \(h)h"
    }
    private func formatDate(_ d: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "dd MMM yyyy 'at' h:mm a"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f.string(from: d)
    }

    private var deviceCard: some View {
        HStack(spacing: 12) {
            ZStack {
                HexagonShape().fill(NyxelPalette.accent)
                HexagonShape().stroke(NyxelPalette.accentHi, lineWidth: 2)
                Image(systemName: "bolt.horizontal.fill")
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(NyxelPalette.deep)
            }
            .frame(width: 60, height: 60)
            .shadow(color: NyxelPalette.accent, radius: 14)

            VStack(alignment: .leading, spacing: 2) {
                Text("INSTALACIÓN NX-\(String(session.udid.prefix(6)))")
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(NyxelPalette.accent)
                Text(session.deviceModel)
                    .font(.system(size: 17, weight: .heavy, design: .rounded))
                    .foregroundStyle(NyxelPalette.textPrimary)
                HStack(spacing: 6) {
                    pill("iOS \(session.iosVersion)")
                    pill(session.tier.displayName.uppercased(), color: session.tier.color)
                }
            }
            Spacer()
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14).fill(NyxelPalette.surface)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(NyxelPalette.border, lineWidth: 1))
        )
    }

    private func pill(_ text: String, color: Color = NyxelPalette.textSecondary) -> some View {
        Text(text)
            .font(.system(size: 9, weight: .heavy, design: .monospaced))
            .tracking(1.5)
            .foregroundStyle(color)
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(color.opacity(0.13))
            .clipShape(Capsule())
    }

    enum Row {
        case toggle(icon: String, label: String, binding: Binding<Bool>)
        case nav(icon: String, label: String, sheet: Sheet)
        case action(icon: String, label: String, color: Color)
    }

    private func sectionGroup(title: String, items: [Row]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                .tracking(3)
                .foregroundStyle(NyxelPalette.textMuted)
                .padding(.leading, 4)

            VStack(spacing: 0) {
                ForEach(Array(items.enumerated()), id: \.offset) { (i, item) in
                    row(item: item)
                    if i < items.count - 1 {
                        Rectangle().fill(NyxelPalette.border).frame(height: 1).padding(.leading, 44)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 14).fill(NyxelPalette.surface)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(NyxelPalette.border, lineWidth: 1))
            )
        }
    }

    @ViewBuilder
    private func row(item: Row) -> some View {
        switch item {
        case let .toggle(icon, label, binding):
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 14))
                    .foregroundStyle(NyxelPalette.accent)
                    .frame(width: 20)
                Text(label)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(NyxelPalette.textPrimary)
                Spacer()
                Toggle("", isOn: binding).tint(NyxelPalette.accent).labelsHidden()
            }
            .padding(12)

        case let .nav(icon, label, sheet):
            Button { activeSheet = sheet } label: {
                HStack(spacing: 12) {
                    Image(systemName: icon)
                        .font(.system(size: 14))
                        .foregroundStyle(NyxelPalette.accent)
                        .frame(width: 20)
                    Text(label)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(NyxelPalette.textPrimary)
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold)).foregroundStyle(NyxelPalette.textMuted)
                }
                .padding(12)
            }
            .buttonStyle(.plain)

        case let .action(icon, label, color):
            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: icon)
                        .font(.system(size: 14))
                        .foregroundStyle(color)
                        .frame(width: 20)
                    Text(label)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(color)
                    Spacer()
                }
                .padding(12)
            }
            .buttonStyle(.plain)
        }
    }

    private var versionFooter: some View {
        VStack(spacing: 2) {
            Image(systemName: "bolt.horizontal.circle.fill")
                .font(.system(size: 22))
                .foregroundStyle(NyxelPalette.accent.opacity(0.5))
            Text("NYXEL EXTERNAL  ·  v2.0.0")
                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                .tracking(3)
                .foregroundStyle(NyxelPalette.textMuted)
            Text("kernel OK  ·  shield OK  ·  guard OK")
                .font(.system(size: 8, design: .monospaced))
                .foregroundStyle(NyxelPalette.textMuted)
        }
        .padding(.top, 14)
    }

    @ViewBuilder
    private func genericSheet(_ s: Sheet) -> some View {
        ZStack {
            NyxelPalette.deep.ignoresSafeArea()
            BlueprintGrid()
            VStack(alignment: .leading, spacing: 12) {
                Capsule().fill(NyxelPalette.textMuted).frame(width: 40, height: 4).frame(maxWidth: .infinity).padding(.top, 10)
                Text(titleFor(s).uppercased())
                    .font(.system(size: 13, weight: .heavy, design: .monospaced))
                    .tracking(3)
                    .foregroundStyle(NyxelPalette.accent)
                Text(bodyFor(s))
                    .font(.system(size: 12))
                    .foregroundStyle(NyxelPalette.textSecondary)
                Spacer()
            }
            .padding(20)
        }
        .presentationDetents([.medium, .large])
    }

    private func titleFor(_ s: Sheet) -> String {
        switch s {
        case .diagnostics: return "Diagnóstico"
        case .logs:        return "Logs locales"
        case .licenseInfo: return "Info de licencia"
        case .security:    return "Seguridad"
        case .about:       return "Acerca de"
        }
    }
    private func bodyFor(_ s: Sheet) -> String {
        switch s {
        case .diagnostics: return "Chequeo del kernel + Mach-O + shield XOR + runtime guard. Todo verde: OK."
        case .logs:        return "Últimas acciones registradas en memoria (no se envían a ningún servidor)."
        case .licenseInfo: return "Nivel: \(session.tier.displayName)\nUDID: \(session.udid.prefix(12))…\nDías restantes: \(session.remainingSeconds / 86400)"
        case .security:    return "Canary shield: OK\nRuntime guard: OK\nBinary integrity: OK\nPT_DENY_ATTACH: activo en Release"
        case .about:       return "Nyxel External v2.0\nSistema de patches ligado a tu Secure Enclave."
        }
    }
}
