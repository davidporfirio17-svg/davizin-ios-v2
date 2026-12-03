import SwiftUI

/// Barra flotante estilo Jarvis — no está pegada al borde inferior, flota
/// con margen y glassmorphism.
struct FloatingTabBar: View {
    @Binding var selected: TabItem

    enum TabItem: Int, CaseIterable, Identifiable {
        case aim, holo, outfit, config
        var id: Int { rawValue }
        var icon: String {
            switch self {
            case .aim:    return "scope"
            case .holo:   return "sparkles.square.filled.on.square"
            case .outfit: return "tshirt.fill"
            case .config: return "slider.horizontal.3"
            }
        }
        var label: String {
            switch self {
            case .aim:    return "AIM"
            case .holo:   return "HOLO"
            case .outfit: return "OUTFIT"
            case .config: return "CONFIG"
            }
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(TabItem.allCases) { tab in
                Button {
                    UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                        selected = tab
                    }
                } label: {
                    tabButton(for: tab)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(NyxelPalette.surfaceHi.opacity(0.85))
                .background(
                    RoundedRectangle(cornerRadius: 22)
                        .fill(.ultraThinMaterial)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 22)
                        .stroke(NyxelPalette.border, lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.4), radius: 20, y: 6)
                .shadow(color: NyxelPalette.accent.opacity(0.15), radius: 20)
        )
        .padding(.horizontal, 16)
    }

    @ViewBuilder
    private func tabButton(for tab: TabItem) -> some View {
        let isSelected = selected == tab
        VStack(spacing: 2) {
            ZStack {
                if isSelected {
                    Capsule()
                        .fill(NyxelPalette.accent)
                        .frame(width: 44, height: 28)
                        .shadow(color: NyxelPalette.accent, radius: 10)
                        .transition(.scale.combined(with: .opacity))
                }
                Image(systemName: tab.icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(isSelected ? NyxelPalette.deep : NyxelPalette.textSecondary)
            }
            Text(tab.label)
                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                .tracking(1.5)
                .foregroundStyle(isSelected ? NyxelPalette.accent : NyxelPalette.textMuted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 2)
        .contentShape(Rectangle())
    }
}
