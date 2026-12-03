import SwiftUI

struct DeviceInfoView: View {
    let onNext: () -> Void
    @EnvironmentObject var session: NyxelSession
    @State private var copiedUDID: Bool = false

    var body: some View {
        ScrollView {
            VStack(spacing: NyxelSpacing.xl) {
                header

                GlassCard {
                    VStack(spacing: NyxelSpacing.lg) {
                        row(icon: "iphone.gen3", label: "Modelo", value: session.deviceModel)
                        divider
                        row(icon: "cpu", label: "iOS", value: session.iosVersion)
                        divider
                        udidRow
                        divider
                        row(icon: "lock.shield.fill", label: "Secure Enclave", value: "Disponible", valueColor: NyxelPalette.success)
                        divider
                        row(icon: "wifi", label: "Red", value: "Wi-Fi")
                        divider
                        row(icon: "battery.100", label: "Batería", value: batteryLevel())
                    }
                }
                .padding(.horizontal, NyxelSpacing.xl)

                GlassCard(borderGlow: false) {
                    HStack(spacing: NyxelSpacing.md) {
                        Image(systemName: "shield.lefthalf.filled")
                            .font(.system(size: 20))
                            .foregroundStyle(NyxelPalette.accent)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Privacidad garantizada")
                                .font(NyxelType.bodyBold)
                                .foregroundStyle(NyxelPalette.textPrimary)
                            Text("Estos datos nunca salen de tu iPhone sin tu permiso.")
                                .font(NyxelType.caption)
                                .foregroundStyle(NyxelPalette.textSecondary)
                        }
                    }
                }
                .padding(.horizontal, NyxelSpacing.xl)

                NyxelButton(title: "Continuar", icon: "arrow.right", action: onNext)
                    .padding(.horizontal, NyxelSpacing.xl)
                    .padding(.bottom, NyxelSpacing.xxl)
            }
            .padding(.top, NyxelSpacing.xl)
        }
    }

    private var header: some View {
        VStack(spacing: NyxelSpacing.sm) {
            Image(systemName: "iphone.gen3.radiowaves.left.and.right")
                .font(.system(size: 44))
                .foregroundStyle(NyxelPalette.accent)
                .shadow(color: NyxelPalette.accent, radius: 16)
                .padding(.bottom, NyxelSpacing.sm)
            Text("Tu dispositivo")
                .font(NyxelType.title)
                .foregroundStyle(NyxelPalette.textPrimary)
            Text("Información que identificará tu iPhone")
                .font(NyxelType.subtitle)
                .foregroundStyle(NyxelPalette.textMuted)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, NyxelSpacing.xl)
    }

    private func row(icon: String, label: String, value: String, valueColor: Color = NyxelPalette.textPrimary) -> some View {
        HStack(spacing: NyxelSpacing.md) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(NyxelPalette.accent)
                .frame(width: 24)
            Text(label)
                .font(NyxelType.body)
                .foregroundStyle(NyxelPalette.textSecondary)
            Spacer()
            Text(value)
                .font(NyxelType.bodyBold)
                .foregroundStyle(valueColor)
        }
    }

    private var udidRow: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: NyxelSpacing.md) {
                Image(systemName: "number")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(NyxelPalette.accent)
                    .frame(width: 24)
                Text("UDID")
                    .font(NyxelType.body)
                    .foregroundStyle(NyxelPalette.textSecondary)
                Spacer()
                Button {
                    UIPasteboard.general.string = session.udid
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation { copiedUDID = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        withAnimation { copiedUDID = false }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: copiedUDID ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 11, weight: .semibold))
                        Text(copiedUDID ? "Copiado" : "Copiar")
                            .font(NyxelType.micro)
                    }
                    .foregroundStyle(copiedUDID ? NyxelPalette.success : NyxelPalette.accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(
                        (copiedUDID ? NyxelPalette.success : NyxelPalette.accent).opacity(0.15)
                    )
                    .clipShape(Capsule())
                }
            }
            Text(session.udid)
                .font(NyxelType.monoSmall)
                .foregroundStyle(NyxelPalette.textMuted)
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(.leading, 36)
        }
    }

    private var divider: some View {
        Rectangle().fill(NyxelPalette.border).frame(height: 1)
    }

    private func batteryLevel() -> String {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let level = Int(UIDevice.current.batteryLevel * 100)
        return level >= 0 ? "\(level)%" : "—"
    }
}
