import SwiftUI

struct HologramasView: View {
    private var holos: [MockData.Mode] {
        MockData.modes.filter { $0.category == .hologram }
    }

    @State private var selected: Int = 0

    var body: some View {
        ScrollView {
            VStack(spacing: NyxelSpacing.lg) {
                header
                carousel
                thumbStrip
                info
                NyxelButton(title: "Activar holograma", icon: "bolt.fill") {}
                    .padding(.horizontal, NyxelSpacing.lg)
                Spacer().frame(height: NyxelSpacing.xl)
            }
            .padding(.top, NyxelSpacing.lg)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Hologramas")
                .font(NyxelType.title)
                .foregroundStyle(NyxelPalette.textPrimary)
            Text("Shaders RGB personalizables")
                .font(NyxelType.caption)
                .foregroundStyle(NyxelPalette.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, NyxelSpacing.lg)
    }

    private var carousel: some View {
        TabView(selection: $selected) {
            ForEach(Array(holos.enumerated()), id: \.offset) { (i, h) in
                holoCard(h).tag(i).padding(.horizontal, NyxelSpacing.lg)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .frame(height: 320)
    }

    private func holoCard(_ h: MockData.Mode) -> some View {
        ZStack {
            // Background gradient que simula el shader
            RoundedRectangle(cornerRadius: NyxelRadius.xl)
                .fill(
                    LinearGradient(
                        colors: colorsFor(h),
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    )
                )
            // Overlay de "estrellas"
            RoundedRectangle(cornerRadius: NyxelRadius.xl)
                .fill(
                    RadialGradient(
                        colors: [NyxelPalette.textPrimary.opacity(0.15), .clear],
                        center: .center, startRadius: 0, endRadius: 150
                    )
                )
            VStack {
                HStack {
                    NyxelPill(text: h.tier.displayName, icon: "star.fill", color: h.tier.color)
                    Spacer()
                    NyxelPill(text: "Holograma", icon: "sparkles", color: NyxelPalette.textPrimary.opacity(0.9))
                }
                Spacer()
                VStack(alignment: .leading, spacing: 4) {
                    Text(h.name)
                        .font(NyxelType.display)
                        .foregroundStyle(NyxelPalette.textPrimary)
                        .shadow(color: .black.opacity(0.6), radius: 4)
                    Text(h.description)
                        .font(NyxelType.caption)
                        .foregroundStyle(NyxelPalette.textPrimary.opacity(0.85))
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(NyxelSpacing.lg)
        }
        .shadow(color: colorsFor(h).first?.opacity(0.6) ?? .clear, radius: 20)
    }

    private func colorsFor(_ h: MockData.Mode) -> [Color] {
        switch h.id {
        case "holo-rgb":
            return [Color(hex: 0xFF0088), Color(hex: 0x8800FF), Color(hex: 0x00D4FF)]
        case "holo-wz":
            return [Color(hex: 0xFFB800), Color(hex: 0xFF5500), Color(hex: 0x880033)]
        case "holo-jay":
            return [Color(hex: 0x00FF88), Color(hex: 0x00D4FF), Color(hex: 0x0088CC)]
        default:
            return [NyxelPalette.accent, NyxelPalette.accentDeep]
        }
    }

    private var thumbStrip: some View {
        HStack(spacing: NyxelSpacing.sm) {
            ForEach(0..<holos.count, id: \.self) { i in
                Capsule()
                    .fill(selected == i ? NyxelPalette.accent : NyxelPalette.border)
                    .frame(width: selected == i ? 28 : 8, height: 4)
                    .animation(.spring(response: 0.3), value: selected)
            }
        }
    }

    private var info: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: NyxelSpacing.sm) {
                Text("¿Qué es un holograma?")
                    .font(NyxelType.bodyBold)
                    .foregroundStyle(NyxelPalette.textPrimary)
                Text("Reemplazan los shaders del juego para dar un efecto visual RGB personalizado. Se aplican solos cuando activas un modo con esta opción.")
                    .font(NyxelType.caption)
                    .foregroundStyle(NyxelPalette.textSecondary)
            }
        }
        .padding(.horizontal, NyxelSpacing.lg)
    }
}
