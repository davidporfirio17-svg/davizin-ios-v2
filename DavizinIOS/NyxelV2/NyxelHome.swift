import SwiftUI

// NyxelHome — dashboard post-login tipo Apple TV.
// Reglas estrictas: SIN GeometryReader, SIN .frame(width:), SIN .clipped(),
// SIN .sheet / .fullScreenCover, padding horizontal simetrico, maxWidth:.infinity
// ANTES de cualquier .padding en cada fila, sombras <= 12.

struct NyxelHome: View {
    enum ModeTile: Int, CaseIterable, Identifiable {
        case aim, holo, outfit, config
        var id: Int { rawValue }

        var title: String {
            switch self {
            case .aim:    return "Aim"
            case .holo:   return "Holo"
            case .outfit: return "Outfit"
            case .config: return "Config"
            }
        }
        var subtitle: String {
            switch self {
            case .aim:    return "Precision y seguimiento"
            case .holo:   return "Vista tactica en 3D"
            case .outfit: return "Cambia tu operador"
            case .config: return "Ajustes del motor"
            }
        }
        var icon: String {
            switch self {
            case .aim:    return "scope"
            case .holo:   return "cube.transparent"
            case .outfit: return "tshirt.fill"
            case .config: return "slider.horizontal.3"
            }
        }
    }

    var onLogout: () -> Void = {}

    @State private var lastTappedMode: ModeTile? = nil

    var body: some View {
        ZStack {
            NyxelBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 24) {
                    appBar
                    hero
                    sectionHeader(title: "Modos", caption: "Elige tu flujo")
                    modesGrid
                    sectionHeader(title: "Rendimiento", caption: "Tiempo real")
                    statsRow
                    sectionHeader(title: "Rapido", caption: "Accesos")
                    quickRow
                    Spacer(minLength: 8)
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 20)
                .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: App bar

    private var appBar: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(NyxelPalette.accentSoft(0.14))
                    .frame(width: 34, height: 34)
                Circle()
                    .stroke(NyxelPalette.accent.opacity(0.6), lineWidth: 1)
                    .frame(width: 34, height: 34)
                Image(systemName: "square.stack.3d.up.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(NyxelPalette.accent)
            }

            Text("NYXEL")
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .tracking(3)
                .foregroundStyle(NyxelPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button { } label: {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(NyxelPalette.textSecondary)
                    .padding(10)
                    .background(
                        Circle().fill(NyxelPalette.surfaceHi)
                    )
                    .overlay(
                        Circle().stroke(NyxelPalette.border, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    // MARK: Hero

    private var hero: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Hola, operador")
                .font(.system(size: 26, weight: .bold, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("Tu sesion NX-v2 esta activa. Elige un modo para empezar.")
                .font(.system(size: 13))
                .foregroundStyle(NyxelPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            // 3D character preview placeholder
            VStack(spacing: 10) {
                ZStack {
                    LinearGradient(
                        colors: [
                            NyxelPalette.accentSoft(0.22),
                            NyxelPalette.accentDeep.opacity(0.10),
                            .clear
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    VStack(spacing: 8) {
                        Image(systemName: "figure.stand")
                            .font(.system(size: 64, weight: .light))
                            .foregroundStyle(NyxelPalette.accent)
                            .shadow(color: NyxelPalette.accent.opacity(0.5), radius: 10, x: 0, y: 0)
                        Text("Vista 3D del operador")
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .tracking(1.4)
                            .foregroundStyle(NyxelPalette.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text("preview  ·  NX-v2 motor grafico")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(NyxelPalette.textMuted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.5)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 20)
                    .frame(maxWidth: .infinity, alignment: .center)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 200)
                .background(
                    RoundedRectangle(cornerRadius: NyxelRadius.lg)
                        .fill(NyxelPalette.surface)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: NyxelRadius.lg)
                        .stroke(
                            LinearGradient(
                                colors: [
                                    NyxelPalette.accent.opacity(0.7),
                                    NyxelPalette.accent.opacity(0.15)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 1
                        )
                )
            }
            .frame(maxWidth: .infinity, alignment: .center)

            // Status chip row
            HStack(spacing: 8) {
                statusChip(icon: "shield.fill", text: "Licencia  ·  semana", tone: .success)
                statusChip(icon: "checkmark.seal.fill", text: "UDID verificado", tone: .accent)
                statusChip(icon: "person.fill", text: "UID FF vinculado", tone: .accent)
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 18)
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

    private enum ChipTone { case success, accent }

    private func statusChip(icon: String, text: String, tone: ChipTone) -> some View {
        let fg: Color = (tone == .success) ? NyxelPalette.success : NyxelPalette.accent
        return HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(fg)
            Text(text)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .tracking(0.6)
                .foregroundStyle(NyxelPalette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .center)
        .background(
            RoundedRectangle(cornerRadius: 999)
                .fill(fg.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 999)
                .stroke(fg.opacity(0.35), lineWidth: 1)
        )
    }

    // MARK: Section header

    private func sectionHeader(title: String, caption: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            Spacer(minLength: 0)

            Text(caption)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(NyxelPalette.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    // MARK: Modes grid

    private var modesGrid: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)],
            spacing: 16
        ) {
            ForEach(ModeTile.allCases) { tile in
                modeCard(tile)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func modeCard(_ tile: ModeTile) -> some View {
        Button {
            lastTappedMode = tile
            print("[Nyxel] tap mode \(tile.title)")
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: NyxelRadius.md)
                        .fill(NyxelPalette.accentSoft(0.14))
                        .frame(height: 48)
                    Image(systemName: tile.icon)
                        .font(.system(size: 26, weight: .semibold))
                        .foregroundStyle(NyxelPalette.accent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(tile.title)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(NyxelPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(tile.subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(NyxelPalette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: NyxelRadius.lg)
                    .fill(NyxelPalette.surfaceHi)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NyxelRadius.lg)
                    .stroke(
                        LinearGradient(
                            colors: [
                                NyxelPalette.accent.opacity(0.75),
                                NyxelPalette.accent.opacity(0.10)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            )
            .shadow(
                color: NyxelPalette.accent.opacity(lastTappedMode == tile ? 0.35 : 0.12),
                radius: 10, x: 0, y: 0
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: Stats

    private var statsRow: some View {
        HStack(spacing: 10) {
            statTile(label: "FPS", value: "120", trend: "+6")
            statTile(label: "Latencia", value: "28ms", trend: "-3")
            statTile(label: "Sesion", value: "02:14", trend: "activa")
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private func statTile(label: String, value: String, trend: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(NyxelPalette.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(trend)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(NyxelPalette.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: NyxelRadius.md)
                .fill(NyxelPalette.surfaceHi)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NyxelRadius.md)
                .stroke(NyxelPalette.border, lineWidth: 1)
        )
    }

    // MARK: Quick actions

    private var quickRow: some View {
        HStack(spacing: 12) {
            quickCard(icon: "trash", title: "Limpiar sesion", subtitle: "Borra cache local") { }
            quickCard(icon: "person.2.fill", title: "Cambiar cuenta", subtitle: "Reinicia vinculo") {
                onLogout()
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private func quickCard(icon: String, title: String, subtitle: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(NyxelPalette.accent)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(title)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(NyxelPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(NyxelPalette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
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
    }

    // MARK: Footer

    private var footer: some View {
        VStack(spacing: 4) {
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
