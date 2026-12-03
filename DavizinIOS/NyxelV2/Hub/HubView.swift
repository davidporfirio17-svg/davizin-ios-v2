import SwiftUI

struct HubView: View {
    @State private var tab: Tab = .home

    enum Tab: Int, CaseIterable {
        case home, modos, hologramas, cuenta
        var title: String {
            switch self {
            case .home:       return "Inicio"
            case .modos:      return "Modos"
            case .hologramas: return "Holos"
            case .cuenta:     return "Cuenta"
            }
        }
        var icon: String {
            switch self {
            case .home:       return "house.fill"
            case .modos:      return "square.grid.2x2.fill"
            case .hologramas: return "sparkles"
            case .cuenta:     return "person.crop.circle.fill"
            }
        }
    }

    var body: some View {
        ZStack {
            NyxelBackground()
            VStack(spacing: 0) {
                Group {
                    switch tab {
                    case .home:       HomeView()
                    case .modos:      ModosView()
                    case .hologramas: HologramasView()
                    case .cuenta:     CuentaView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                tabBar
            }
        }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(Tab.allCases, id: \.self) { t in
                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                        tab = t
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: t.icon)
                            .font(.system(size: 22, weight: tab == t ? .bold : .regular))
                            .foregroundStyle(tab == t ? NyxelPalette.accent : NyxelPalette.textMuted)
                            .scaleEffect(tab == t ? 1.1 : 1.0)
                            .shadow(color: tab == t ? NyxelPalette.accent : .clear, radius: 10)
                        Text(t.title)
                            .font(NyxelType.micro)
                            .foregroundStyle(tab == t ? NyxelPalette.accent : NyxelPalette.textMuted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, NyxelSpacing.sm)
                }
            }
        }
        .padding(.top, NyxelSpacing.sm)
        .padding(.bottom, NyxelSpacing.lg)
        .background(
            NyxelPalette.surfaceHi
                .overlay(
                    Rectangle()
                        .fill(NyxelPalette.border)
                        .frame(height: 1), alignment: .top
                )
        )
    }
}
