import SwiftUI

struct HomeView: View {
    @EnvironmentObject var session: NyxelSession
    @State private var pulseActive = false

    var body: some View {
        ScrollView {
            VStack(spacing: NyxelSpacing.lg) {
                topBar
                tierCard
                quickActions
                statusCard
                recentActivity
                Spacer().frame(height: NyxelSpacing.xl)
            }
            .padding(.horizontal, NyxelSpacing.lg)
            .padding(.top, NyxelSpacing.lg)
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                pulseActive = true
            }
        }
    }

    private var topBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Hola de nuevo")
                    .font(NyxelType.caption)
                    .foregroundStyle(NyxelPalette.textMuted)
                Text("Nyxel External")
                    .font(NyxelType.title)
                    .foregroundStyle(NyxelPalette.textPrimary)
            }
            Spacer()
            Image(systemName: "bell.fill")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(NyxelPalette.accent)
                .padding(10)
                .background(NyxelPalette.surfaceHi)
                .clipShape(Circle())
        }
    }

    private var tierCard: some View {
        GlassCard {
            HStack(spacing: NyxelSpacing.lg) {
                ZStack {
                    Circle()
                        .fill(session.tier.color.opacity(0.2))
                        .frame(width: 70, height: 70)
                    Circle()
                        .fill(session.tier.color)
                        .frame(width: 50, height: 50)
                        .shadow(color: session.tier.color, radius: 12)
                    Image(systemName: tierIcon)
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(NyxelPalette.deep)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(session.tier.displayName.uppercased())
                        .font(NyxelType.sectionTitle)
                        .foregroundStyle(session.tier.color)
                    Text("Expira en \(daysRemaining) días")
                        .font(NyxelType.caption)
                        .foregroundStyle(NyxelPalette.textSecondary)
                    progressBar
                }
                Spacer()
            }
        }
    }

    private var progressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(NyxelPalette.surfaceTop).frame(height: 6)
                Capsule()
                    .fill(
                        LinearGradient(colors: [session.tier.color, session.tier.color.opacity(0.6)],
                                       startPoint: .leading, endPoint: .trailing)
                    )
                    .frame(width: max(8, geo.size.width * 0.72), height: 6)
                    .shadow(color: session.tier.color, radius: 8)
            }
        }
        .frame(height: 6)
    }

    private var quickActions: some View {
        HStack(spacing: NyxelSpacing.md) {
            actionCard(icon: "square.grid.2x2.fill",  label: "Elegir modo",     color: NyxelPalette.accent)
            actionCard(icon: "sparkles",              label: "Hologramas",      color: NyxelPalette.warning)
            actionCard(icon: "arrow.counterclockwise",label: "Limpiar",         color: NyxelPalette.success)
        }
    }

    private func actionCard(icon: String, label: String, color: Color) -> some View {
        VStack(spacing: NyxelSpacing.sm) {
            Image(systemName: icon)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(color)
                .shadow(color: color.opacity(0.5), radius: 8)
            Text(label)
                .font(NyxelType.caption)
                .foregroundStyle(NyxelPalette.textPrimary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, NyxelSpacing.lg)
        .background(
            RoundedRectangle(cornerRadius: NyxelRadius.lg)
                .fill(NyxelPalette.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: NyxelRadius.lg)
                        .stroke(color.opacity(0.25), lineWidth: 1)
                )
        )
    }

    private var statusCard: some View {
        GlassCard(borderGlow: false) {
            VStack(alignment: .leading, spacing: NyxelSpacing.md) {
                HStack {
                    Text("Estado actual")
                        .font(NyxelType.sectionTitle)
                        .foregroundStyle(NyxelPalette.textPrimary)
                    Spacer()
                    HStack(spacing: 6) {
                        Circle()
                            .fill(NyxelPalette.success)
                            .frame(width: 8, height: 8)
                            .scaleEffect(pulseActive ? 1.4 : 1.0)
                            .shadow(color: NyxelPalette.success, radius: 6)
                        Text("Listo")
                            .font(NyxelType.caption)
                            .foregroundStyle(NyxelPalette.success)
                    }
                }
                HStack(spacing: NyxelSpacing.md) {
                    statusItem(label: "Sistema",   value: "iOS \(session.iosVersion)", icon: "checkmark.circle.fill")
                    statusItem(label: "Dispositivo", value: "Vinculado",  icon: "lock.shield.fill")
                    statusItem(label: "FF",        value: "Detectado",  icon: "gamecontroller.fill")
                }
            }
        }
    }

    private func statusItem(label: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundStyle(NyxelPalette.accent)
            Text(label)
                .font(NyxelType.micro)
                .foregroundStyle(NyxelPalette.textMuted)
            Text(value)
                .font(NyxelType.caption)
                .foregroundStyle(NyxelPalette.textPrimary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(NyxelSpacing.md)
        .background(NyxelPalette.surfaceHi)
        .clipShape(RoundedRectangle(cornerRadius: NyxelRadius.md))
    }

    private var recentActivity: some View {
        GlassCard(borderGlow: false) {
            VStack(alignment: .leading, spacing: NyxelSpacing.md) {
                HStack {
                    Text("Actividad reciente")
                        .font(NyxelType.sectionTitle)
                        .foregroundStyle(NyxelPalette.textPrimary)
                    Spacer()
                    Text("Ver todo")
                        .font(NyxelType.caption)
                        .foregroundStyle(NyxelPalette.accent)
                }
                ForEach(MockData.recentActivity.prefix(4)) { log in
                    HStack(spacing: NyxelSpacing.md) {
                        Image(systemName: log.type.icon)
                            .font(.system(size: 14))
                            .foregroundStyle(log.type.color)
                            .frame(width: 20)
                        Text(log.message)
                            .font(NyxelType.caption)
                            .foregroundStyle(NyxelPalette.textPrimary)
                        Spacer()
                        Text(relativeTime(log.timestamp))
                            .font(NyxelType.micro)
                            .foregroundStyle(NyxelPalette.textMuted)
                    }
                    if log.id != MockData.recentActivity.prefix(4).last?.id {
                        Rectangle().fill(NyxelPalette.border).frame(height: 1)
                    }
                }
            }
        }
    }

    private var daysRemaining: Int { session.remainingSeconds / 86400 }

    private var tierIcon: String {
        switch session.tier {
        case .basic:    return "star"
        case .pro:      return "star.fill"
        case .reseller: return "crown"
        case .owner:    return "crown.fill"
        }
    }

    private func relativeTime(_ date: Date) -> String {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .abbreviated
        return f.localizedString(for: date, relativeTo: Date())
    }
}
