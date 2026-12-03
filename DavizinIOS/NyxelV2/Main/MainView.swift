import SwiftUI

struct MainView: View {
    @EnvironmentObject var session: NyxelSession
    @State private var tab: FloatingTabBar.TabItem = .aim

    var body: some View {
        ZStack {
            NyxelBackground()
            BlueprintGrid()
            EmberParticlesOverlay(count: 18, color: NyxelPalette.accent.opacity(0.5))

            VStack(spacing: 0) {
                TopHUD(session: session)
                ZStack {
                    switch tab {
                    case .aim:    AimScreen()
                    case .holo:   HoloScreen()
                    case .outfit: OutfitScreen()
                    case .config: ConfigScreen()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.bottom, 80) // deja hueco para la FloatingTabBar
            }

            VStack {
                Spacer()
                FloatingTabBar(selected: $tab)
                    .padding(.bottom, 10)
            }
        }
    }
}

/// Barra superior estilo HUD — status del sistema, nivel, bateria.
struct TopHUD: View {
    let session: NyxelSession

    var body: some View {
        HStack(spacing: 10) {
            // Icono bolt con glow
            Image(systemName: "bolt.horizontal.circle.fill")
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(NyxelPalette.accent)
                .shadow(color: NyxelPalette.accent, radius: 10)

            VStack(alignment: .leading, spacing: 0) {
                Text("NYXEL")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .tracking(3)
                    .foregroundStyle(NyxelPalette.textPrimary)
                Text("EXTERNAL · v2")
                    .font(.system(size: 8, weight: .semibold, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(NyxelPalette.accent)
            }

            Spacer()

            hudChip(icon: "checkmark.seal.fill", label: session.tier.displayName.uppercased(), color: session.tier.color)
            hudChip(icon: "clock.fill", label: "\(session.remainingSeconds / 86400)D", color: NyxelPalette.accent)
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 10)
        .overlay(
            Rectangle().fill(NyxelPalette.border).frame(height: 1).opacity(0.6),
            alignment: .bottom
        )
    }

    private func hudChip(icon: String, label: String, color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 10, weight: .bold))
            Text(label).font(.system(size: 10, weight: .heavy, design: .monospaced)).tracking(1.5)
        }
        .foregroundStyle(color)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(color.opacity(0.13))
        .overlay(Capsule().stroke(color.opacity(0.35), lineWidth: 0.5))
        .clipShape(Capsule())
    }
}
