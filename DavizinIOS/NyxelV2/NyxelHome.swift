import SwiftUI

// NyxelHome — port fiel al screenshot "APPLE TV" del Kernal real.
// Jerarquia visual:
//   1) Top bar: titulo gigante NYXEL+TV (cola cyan) + "iOS 26.5.2" + ellipsis
//   2) Hero: personaje 3D con chips flotantes (CABEZA / CUELLO / PECHO),
//      card lateral del skin del arma, boton circular tipo obturador
//   3) Card "FREE FIRE · INFO DEL JUEGO [OB55]" con chip EN LINEA, sub-card
//      VERSION EXACTA 1.132.21 y grid 3 col JUGADOR / NIVEL / CLAN
//   4) Tab bar inferior: Inicio / Estado / Recargas
//
// Reglas de layout (no negociables):
//   SIN GeometryReader, SIN .frame(width:), SIN .clipped(), SIN modales,
//   SIN .offset(x:) con x!=0, padding horizontal simetrico, maxWidth:.infinity
//   ANTES de .padding, sombras <= 12, LazyVGrid con GridItem(.flexible()).

private enum NyxelCharacter: String, CaseIterable, Identifiable {
    case ruok = "Ruok"
    case fabele = "Fabele"
    case sakura = "Sakura Golden"

    var id: String { rawValue }
    var label: String { rawValue }
    var tagline: String {
        switch self {
        case .ruok:   return "Sniper · Precisión"
        case .fabele: return "Rush · Movilidad"
        case .sakura: return "Aura · Oro"
        }
    }
    var tint: Color {
        switch self {
        case .ruok:   return .cyan
        case .fabele: return .mint
        case .sakura: return Color(red: 1.0, green: 0.78, blue: 0.2) // gold
        }
    }
    var symbol: String {
        switch self {
        case .ruok:   return "scope"
        case .fabele: return "figure.run"
        case .sakura: return "sparkles"
        }
    }
    var holoAsset: String {
        switch self {
        case .ruok:   return "holo_verde"
        case .fabele: return "holo_fuego"
        case .sakura: return "holo_halloween"
        }
    }
}

private enum NyxelBodyPart: String, CaseIterable, Identifiable {
    case cabeza, cuello, pecho
    var id: String { rawValue }
    var label: String { rawValue.uppercased() }
    // Posición aproximada del punto cyan sobre el personaje, como fracción
    // vertical del hero (height ≈ 520).
    var dotTop: CGFloat {
        switch self {
        case .cabeza: return 150
        case .cuello: return 205
        case .pecho:  return 265
        }
    }
}

struct NyxelHome: View {
    var onLogout: () -> Void = {}

    @State private var activeTab: HomeTab = .inicio
    @State private var selectedCharacter: NyxelCharacter = .ruok

    enum HomeTab: String, CaseIterable, Identifiable {
        case inicio, estado, recargas
        var id: String { rawValue }
    }

    var body: some View {
        ZStack {
            NyxelBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    NyxelHomeTopBar(onLogout: onLogout)
                    NyxelHomeHeroCard(selectedCharacter: $selectedCharacter)
                    NyxelHomeGameInfoCard()
                    NyxelHomeTabBar(active: $activeTab)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 18)
                .frame(maxWidth: .infinity)
            }
        }
    }
}

// MARK: - Top bar
// NYXEL (blanco) + EL cola cyan (truco visual: lo renderizo como "NYX" + "EL")
// Debajo: "iOS 26.5.2". A la derecha: icono de app + boton ellipsis.

private struct NyxelHomeTopBar: View {
    var onLogout: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text("NYX")
                        .font(.system(size: 34, weight: .heavy, design: .rounded))
                        .foregroundStyle(NyxelPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text("EL")
                        .font(.system(size: 34, weight: .heavy, design: .rounded))
                        .foregroundStyle(NyxelPalette.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text("iOS 26.5.2")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(NyxelPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // App icon badge
            ZStack {
                RoundedRectangle(cornerRadius: 9)
                    .fill(
                        LinearGradient(
                            colors: [NyxelPalette.accent, NyxelPalette.accentDeep],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "bolt.horizontal.fill")
                    .font(.system(size: 14, weight: .heavy))
                    .foregroundStyle(NyxelPalette.deep)
            }
            .frame(height: 36)
            .frame(maxWidth: 36)

            // Ellipsis menu
            Menu {
                Button {
                } label: {
                    Label("Actualizar datos", systemImage: "arrow.clockwise")
                }
                Button {
                } label: {
                    Label("Cambiar Player ID", systemImage: "person.crop.circle")
                }
                Divider()
                Button(role: .destructive) {
                    onLogout()
                } label: {
                    Label("Cerrar sesión", systemImage: "rectangle.portrait.and.arrow.right")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(NyxelPalette.textPrimary)
                    .frame(height: 36)
                    .frame(maxWidth: 36)
                    .background(Circle().fill(NyxelPalette.surfaceHi))
                    .overlay(Circle().stroke(NyxelPalette.border, lineWidth: 1))
            }
            .accessibilityLabel("Opciones de NYXEL")
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }
}

// MARK: - Hero card
// Escena nocturna con personaje 3D, chips flotantes y mini-card del skin.

private struct NyxelHomeHeroCard: View {
    @Binding var selectedCharacter: NyxelCharacter
    @State private var activePart: NyxelBodyPart? = .cabeza

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Fondo escena nocturna: navy top -> black bottom
            RoundedRectangle(cornerRadius: NyxelRadius.lg)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(hex: 0x0A1230),
                            Color(hex: 0x060A1F),
                            NyxelPalette.deep
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

            // Glow radial superior (tintado por personaje)
            RadialGradient(
                colors: [selectedCharacter.tint.opacity(0.28), .clear],
                center: .top,
                startRadius: 0,
                endRadius: 260
            )
            .clipShape(RoundedRectangle(cornerRadius: NyxelRadius.lg))

            // Luna dim arriba-centro, ~80pt
            Image(systemName: "moon.circle.fill")
                .font(.system(size: 80, weight: .ultraLight))
                .foregroundStyle(NyxelPalette.textPrimary.opacity(0.25))
                .frame(maxWidth: .infinity, alignment: .top)
                .padding(.top, 20)

            // Estrellas - sparkles esparcidas
            starsLayer

            // Linea diagonal sutil (chip -> personaje), tintada por seleccion
            heroConnectorLines

            // Personaje real (centro, bajando) con glow tintado
            ZStack {
                // Soft radial glow detras del personaje
                RadialGradient(
                    colors: [selectedCharacter.tint.opacity(0.45),
                             selectedCharacter.tint.opacity(0.12),
                             .clear],
                    center: .center,
                    startRadius: 0,
                    endRadius: 150
                )
                .frame(height: 260)
                .frame(maxWidth: 260)
                .blendMode(.plusLighter)

                Image("character_hd")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxHeight: 420)
                    .shadow(color: selectedCharacter.tint.opacity(0.5), radius: 12)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 90)
            .animation(.easeInOut(duration: 0.25), value: selectedCharacter)

            // Holograma lateral del arma (a la altura de la cadera)
            Image(selectedCharacter.holoAsset)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: 140, maxHeight: 80)
                .shadow(color: selectedCharacter.tint.opacity(0.4), radius: 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .padding(.horizontal, 16)
                .padding(.top, 220)
                .animation(.easeInOut(duration: 0.25), value: selectedCharacter)

            // Puntos cyan sobre el personaje para la parte activa
            if let part = activePart {
                Circle()
                    .fill(NyxelPalette.accent)
                    .frame(width: 12, height: 12)
                    .shadow(color: NyxelPalette.accent.opacity(0.9), radius: 6)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, part.dotTop)
                    .animation(.easeInOut(duration: 0.2), value: activePart)
            }

            // Nombre del personaje (top, bajo la luna)
            VStack(spacing: 2) {
                Text(selectedCharacter.label)
                    .font(.system(size: 16, weight: .heavy, design: .rounded))
                    .foregroundStyle(NyxelPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text(selectedCharacter.tagline)
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(NyxelPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 110)

            // Chip CABEZA (top-left)
            partChip(part: .cabeza)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(.horizontal, 14)
                .padding(.top, 150)

            // Chip CUELLO (middle-right)
            partChip(part: .cuello)
                .frame(maxWidth: .infinity, alignment: .topTrailing)
                .padding(.horizontal, 14)
                .padding(.top, 210)

            // Chip PECHO (bottom-left)
            partChip(part: .pecho)
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(.horizontal, 18)
                .padding(.top, 310)

            // Boton circular tipo obturador (bottom-right, medio fuera)
            shutterButton
                .frame(maxWidth: .infinity, alignment: .bottomTrailing)
                .padding(.horizontal, 10)
                .padding(.bottom, 80)

            // Selector de personaje (fila horizontal al fondo del hero)
            characterSelector
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.horizontal, 16)
                .padding(.bottom, 14)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 540)
        .overlay(
            RoundedRectangle(cornerRadius: NyxelRadius.lg)
                .stroke(
                    LinearGradient(
                        colors: [NyxelPalette.accent.opacity(0.5),
                                 NyxelPalette.accent.opacity(0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: NyxelPalette.accent.opacity(0.18), radius: 10, x: 0, y: 0)
    }

    // Estrellas (sparkles) esparcidas en el cielo
    private var starsLayer: some View {
        ZStack {
            Image(systemName: "sparkle")
                .font(.system(size: 8, weight: .regular))
                .foregroundStyle(NyxelPalette.textPrimary.opacity(0.55))
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(.leading, 40)
                .padding(.top, 36)
            Image(systemName: "sparkle")
                .font(.system(size: 6, weight: .regular))
                .foregroundStyle(NyxelPalette.textPrimary.opacity(0.4))
                .frame(maxWidth: .infinity, alignment: .topTrailing)
                .padding(.trailing, 50)
                .padding(.top, 20)
            Image(systemName: "sparkle")
                .font(.system(size: 10, weight: .regular))
                .foregroundStyle(NyxelPalette.textPrimary.opacity(0.6))
                .frame(maxWidth: .infinity, alignment: .topTrailing)
                .padding(.trailing, 80)
                .padding(.top, 70)
            Image(systemName: "sparkle")
                .font(.system(size: 7, weight: .regular))
                .foregroundStyle(NyxelPalette.textPrimary.opacity(0.45))
                .frame(maxWidth: .infinity, alignment: .topLeading)
                .padding(.leading, 90)
                .padding(.top, 60)
        }
    }

    // Lineas diagonales de chip a personaje; cyan intenso si esa parte esta activa
    private var heroConnectorLines: some View {
        ZStack {
            // CABEZA chip (top-left) -> cabeza del personaje
            Path { p in
                p.move(to: CGPoint(x: 90, y: 165))
                p.addLine(to: CGPoint(x: 180, y: 160))
            }
            .stroke(connectorColor(.cabeza), lineWidth: activePart == .cabeza ? 1.5 : 1)

            // CUELLO chip (right) -> cuello
            Path { p in
                p.move(to: CGPoint(x: 240, y: 225))
                p.addLine(to: CGPoint(x: 195, y: 215))
            }
            .stroke(connectorColor(.cuello), lineWidth: activePart == .cuello ? 1.5 : 1)

            // PECHO chip (left) -> pecho
            Path { p in
                p.move(to: CGPoint(x: 90, y: 325))
                p.addLine(to: CGPoint(x: 180, y: 275))
            }
            .stroke(connectorColor(.pecho), lineWidth: activePart == .pecho ? 1.5 : 1)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .animation(.easeInOut(duration: 0.2), value: activePart)
    }

    private func connectorColor(_ part: NyxelBodyPart) -> Color {
        activePart == part
            ? NyxelPalette.accent.opacity(0.85)
            : NyxelPalette.textMuted.opacity(0.35)
    }

    private func partChip(part: NyxelBodyPart) -> some View {
        let isActive = (activePart == part)
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                activePart = isActive ? nil : part
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "person.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(isActive ? NyxelPalette.deep : NyxelPalette.accent)
                Text(part.label)
                    .font(.system(size: 10,
                                  weight: isActive ? .heavy : .bold,
                                  design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(isActive ? NyxelPalette.deep : NyxelPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Image(systemName: isActive ? "checkmark" : "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(isActive ? NyxelPalette.deep : NyxelPalette.textMuted)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                Capsule().fill(isActive
                               ? NyxelPalette.accent
                               : NyxelPalette.deep.opacity(0.75))
            )
            .overlay(
                Capsule().stroke(isActive
                                 ? NyxelPalette.accent
                                 : NyxelPalette.accent.opacity(0.35),
                                 lineWidth: 1)
            )
            .shadow(color: NyxelPalette.accent.opacity(isActive ? 0.45 : 0.18),
                    radius: isActive ? 10 : 6, x: 0, y: 0)
        }
        .buttonStyle(.plain)
    }

    private var shutterButton: some View {
        ZStack {
            Circle()
                .fill(Color.white)
            Circle()
                .stroke(NyxelPalette.accent.opacity(0.45), lineWidth: 2)
                .padding(4)
        }
        .frame(height: 56)
        .frame(maxWidth: 56)
        .shadow(color: Color.black.opacity(0.4), radius: 10, x: 0, y: 4)
    }

    // Fila horizontal con las 3 cards para elegir personaje activo.
    private var characterSelector: some View {
        HStack(spacing: 10) {
            ForEach(NyxelCharacter.allCases) { char in
                characterCard(char)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func characterCard(_ char: NyxelCharacter) -> some View {
        let isActive = (selectedCharacter == char)
        return Button {
            withAnimation(.easeInOut(duration: 0.25)) {
                selectedCharacter = char
            }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: char.symbol)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(char.tint)
                Text(char.label)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundStyle(NyxelPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(NyxelPalette.surfaceHi.opacity(0.7))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isActive ? char.tint : Color.white.opacity(0.08),
                            lineWidth: isActive ? 2 : 1)
            )
            .shadow(color: isActive ? char.tint.opacity(0.35) : .clear,
                    radius: 8, x: 0, y: 0)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Game info card
// FREE FIRE · INFO DEL JUEGO [OB55] + chip EN LINEA
// sub-card VERSION EXACTA 1.132.21 + grid JUGADOR / NIVEL / CLAN

private struct NyxelHomeGameInfoCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Header row
            HStack(spacing: 8) {
                Image(systemName: "hexagon.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(NyxelPalette.accent)
                Text("FREE FIRE")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(NyxelPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("· INFO DEL JUEGO")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .tracking(1.0)
                    .foregroundStyle(NyxelPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Text("OB55")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(NyxelPalette.accent)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(NyxelPalette.accentSoft(0.16)))
                    .overlay(Capsule().stroke(NyxelPalette.accent.opacity(0.45), lineWidth: 1))
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                HStack(spacing: 5) {
                    Circle()
                        .fill(NyxelPalette.success)
                        .frame(height: 7)
                        .frame(maxWidth: 7)
                    Text("EN LÍNEA")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1.1)
                        .foregroundStyle(NyxelPalette.success)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(NyxelPalette.success.opacity(0.12)))
                .overlay(Capsule().stroke(NyxelPalette.success.opacity(0.4), lineWidth: 1))
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Sub-card: VERSION EXACTA
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "tag.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(NyxelPalette.accent)
                    Text("VERSIÓN EXACTA")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1.3)
                        .foregroundStyle(NyxelPalette.textMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(NyxelPalette.deep.opacity(0.7)))
                .overlay(Capsule().stroke(NyxelPalette.border, lineWidth: 1))

                Text("1.132.21")
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .foregroundStyle(NyxelPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text("App 1.132.1 · OB55")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(NyxelPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: NyxelRadius.md)
                    .fill(NyxelPalette.deep.opacity(0.55))
            )
            .overlay(
                RoundedRectangle(cornerRadius: NyxelRadius.md)
                    .stroke(NyxelPalette.border, lineWidth: 1)
            )

            // 3-column grid: JUGADOR / NIVEL / CLAN
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 10),
                          GridItem(.flexible(), spacing: 10),
                          GridItem(.flexible(), spacing: 10)],
                spacing: 10
            ) {
                infoMini(icon: "person.fill", label: "JUGADOR", value: "Safiro91018")
                infoMini(icon: "star.fill",   label: "NIVEL",   value: "NV.51")
                infoMini(icon: "crown.fill",  label: "CLAN",    value: "NO TIENE")
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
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

    private func infoMini(icon: String, label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(NyxelPalette.accent)
                Text(label)
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.1)
                    .foregroundStyle(NyxelPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 64)
        .background(
            RoundedRectangle(cornerRadius: NyxelRadius.sm)
                .fill(NyxelPalette.surfaceHi)
        )
        .overlay(
            RoundedRectangle(cornerRadius: NyxelRadius.sm)
                .stroke(NyxelPalette.border, lineWidth: 1)
        )
    }
}

// MARK: - Tab bar (mock, no navegacion)

private struct NyxelHomeTabBar: View {
    @Binding var active: NyxelHome.HomeTab

    var body: some View {
        HStack(spacing: 10) {
            tabCard(.inicio,   icon: "scope",             label: "Inicio")
            tabCard(.estado,   icon: "waveform.path.ecg", label: "Estado")
            tabCard(.recargas, icon: "crown.fill",        label: "Recargas")
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private func tabCard(_ tab: NyxelHome.HomeTab, icon: String, label: String) -> some View {
        let isActive = (tab == active)
        return Button {
            active = tab
        } label: {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(isActive ? NyxelPalette.accent : NyxelPalette.textMuted)
                Text(label)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(0.6)
                    .foregroundStyle(isActive ? NyxelPalette.accent : NyxelPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: NyxelRadius.lg)
                    .fill(NyxelPalette.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: NyxelRadius.lg)
                    .stroke(isActive ? NyxelPalette.accent.opacity(0.7)
                                     : NyxelPalette.border,
                            lineWidth: 1)
            )
            .shadow(color: isActive ? NyxelPalette.accent.opacity(0.22) : .clear,
                    radius: 8, x: 0, y: 0)
        }
        .buttonStyle(.plain)
    }
}
