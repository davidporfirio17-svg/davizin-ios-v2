import SwiftUI

struct CuentaView: View {
    @EnvironmentObject var session: NyxelSession

    var body: some View {
        ScrollView {
            VStack(spacing: NyxelSpacing.lg) {
                profileCard
                sectionGroup(title: "Licencia", items: [
                    .init(icon: "key.fill", label: "Clave", value: maskedKey),
                    .init(icon: "star.fill", label: "Nivel", value: session.tier.displayName, color: session.tier.color),
                    .init(icon: "calendar", label: "Expira en", value: "\(session.remainingSeconds / 86400) días"),
                ])
                sectionGroup(title: "Dispositivo", items: [
                    .init(icon: "iphone", label: "Modelo", value: session.deviceModel),
                    .init(icon: "cpu", label: "iOS", value: session.iosVersion),
                    .init(icon: "number", label: "UDID", value: shortUdid, monospace: true),
                ])
                sectionGroup(title: "Soporte", items: [
                    .init(icon: "paperplane.fill", label: "Telegram",   value: "@nyxel_support"),
                    .init(icon: "doc.text",         label: "Documentación", value: "Ver online"),
                    .init(icon: "exclamationmark.bubble", label: "Reportar bug", value: "Enviar"),
                ])
                sectionGroup(title: "Avanzado", items: [
                    .init(icon: "gearshape",        label: "Ajustes avanzados",  value: ""),
                    .init(icon: "list.bullet.rectangle", label: "Actividad local",    value: ""),
                    .init(icon: "arrow.counterclockwise", label: "Resetear sesión", value: "", color: NyxelPalette.warning),
                    .init(icon: "rectangle.portrait.and.arrow.right", label: "Cerrar sesión", value: "", color: NyxelPalette.danger),
                ])
                versionFooter
                Spacer().frame(height: NyxelSpacing.xl)
            }
            .padding(.horizontal, NyxelSpacing.lg)
            .padding(.top, NyxelSpacing.lg)
        }
    }

    private var profileCard: some View {
        GlassCard {
            HStack(spacing: NyxelSpacing.lg) {
                ZStack {
                    Circle()
                        .fill(LinearGradient(
                            colors: [session.tier.color, session.tier.color.opacity(0.5)],
                            startPoint: .top, endPoint: .bottom
                        ))
                        .frame(width: 70, height: 70)
                        .shadow(color: session.tier.color, radius: 16)
                    Text(String(session.tier.displayName.prefix(1)))
                        .font(.system(size: 30, weight: .heavy))
                        .foregroundStyle(NyxelPalette.deep)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Usuario Nyxel")
                        .font(NyxelType.sectionTitle)
                        .foregroundStyle(NyxelPalette.textPrimary)
                    Text(session.tier.displayName.uppercased())
                        .font(NyxelType.caption)
                        .foregroundStyle(session.tier.color)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 14))
                    .foregroundStyle(NyxelPalette.textMuted)
            }
        }
    }

    private struct SectionItem {
        let icon: String
        let label: String
        let value: String
        var color: Color = NyxelPalette.textPrimary
        var monospace: Bool = false
    }

    private func sectionGroup(title: String, items: [SectionItem]) -> some View {
        VStack(alignment: .leading, spacing: NyxelSpacing.sm) {
            Text(title.uppercased())
                .font(NyxelType.micro)
                .tracking(2)
                .foregroundStyle(NyxelPalette.textMuted)
                .padding(.leading, NyxelSpacing.md)
            GlassCard(borderGlow: false) {
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.offset) { (i, item) in
                        HStack(spacing: NyxelSpacing.md) {
                            Image(systemName: item.icon)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(NyxelPalette.accent)
                                .frame(width: 24)
                            Text(item.label)
                                .font(NyxelType.body)
                                .foregroundStyle(NyxelPalette.textPrimary)
                            Spacer()
                            Text(item.value)
                                .font(item.monospace ? NyxelType.monoSmall : NyxelType.caption)
                                .foregroundStyle(item.color == .white ? NyxelPalette.textSecondary : item.color)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            if item.value.isEmpty {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11))
                                    .foregroundStyle(NyxelPalette.textMuted)
                            }
                        }
                        .padding(.vertical, 10)
                        if i < items.count - 1 {
                            Rectangle().fill(NyxelPalette.border).frame(height: 1)
                        }
                    }
                }
            }
        }
    }

    private var versionFooter: some View {
        VStack(spacing: 4) {
            Image(systemName: "bolt.horizontal.circle.fill")
                .font(.system(size: 26))
                .foregroundStyle(NyxelPalette.accent.opacity(0.5))
            Text("NYXEL EXTERNAL")
                .font(NyxelType.caption)
                .tracking(3)
                .foregroundStyle(NyxelPalette.textMuted)
            Text("v2.0 · build dev")
                .font(NyxelType.micro)
                .foregroundStyle(NyxelPalette.textMuted)
        }
        .padding(.top, NyxelSpacing.xl)
    }

    private var maskedKey: String {
        session.licenseKey.isEmpty ? "—" : String(session.licenseKey.prefix(4)) + "••••••••" + String(session.licenseKey.suffix(4))
    }
    private var shortUdid: String {
        String(session.udid.prefix(8)) + "…"
    }
}
