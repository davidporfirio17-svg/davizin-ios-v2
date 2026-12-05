import SwiftUI

// NyxelHome — hero ahora es el visor 3D real (rouk3d.html) montado en un
// WKWebView. Toda la UI interactiva del hero (chips CABEZA/CUELLO/PECHO,
// luna, galería holo, rotación del personaje, selector Rouk/Fabele/Sakura)
// la pinta el HTML; aquí solo lo encuadramos.
//
// Jerarquía visual:
//   1) Top bar: titulo NYXEL+TV + "iOS 26.5.2" + ellipsis
//   2) Hero 3D (Hero3DWebView), 540 pt de alto, esquinas 24
//   3) Card "FREE FIRE · INFO DEL JUEGO [OB55]"
//   4) Tab bar inferior: Inicio / Estado / Recargas
//
// Reglas de layout (no negociables):
//   SIN GeometryReader, SIN .frame(width:), SIN .clipped(), SIN modales,
//   SIN .offset(x:) con x!=0, padding horizontal simetrico, maxWidth:.infinity
//   ANTES de .padding, LazyVGrid con GridItem(.flexible()).

struct NyxelHome: View {
    var onLogout: () -> Void = {}

    @State private var activeTab: HomeTab = .inicio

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
                    NyxelHomeHeroCard()
                    NyxelControlDock()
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
// NYXEL (blanco) + EL cola cyan. Debajo: "iOS 26.5.2". Derecha: icono + ellipsis.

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

// MARK: - Control dock
// Botón manual grande tipo "control dock" para activar/desactivar el modo.
// Un solo pill de onyx glass con dos estados visuales. Tap simple alterna.
// Nyxel v2 es pura GUI de momento — el handler solo cambia el estado visual.

private struct NyxelControlDock: View {
    @State private var isActive: Bool = false
    @State private var isHolding: Bool = false

    var body: some View {
        Button(action: {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.72)) {
                isActive.toggle()
            }
            let haptic = UIImpactFeedbackGenerator(style: isActive ? .medium : .light)
            haptic.impactOccurred()
        }) {
            HStack(spacing: 14) {
                // Icono de estado (play/stop) dentro de un círculo
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: isActive
                                    ? [Color(hex: 0x1C1C24), Color(hex: 0x08080C)]
                                    : [Color(hex: 0x14141A), Color(hex: 0x050508)],
                                startPoint: .top, endPoint: .bottom
                            )
                        )
                        .overlay(
                            Circle().stroke(
                                Color.white.opacity(isActive ? 0.28 : 0.1),
                                lineWidth: 0.5
                            )
                        )
                        .shadow(color: .black.opacity(0.8), radius: 10, x: 0, y: 4)
                    if isActive {
                        // Pulso de "vivo" cuando está activo
                        Circle()
                            .stroke(Color.white.opacity(0.55), lineWidth: 1.3)
                            .scaleEffect(isHolding ? 1.0 : 1.15)
                            .opacity(isHolding ? 0.5 : 0.0)
                            .animation(.easeOut(duration: 1.2).repeatForever(autoreverses: false), value: isHolding)
                            .onAppear { isHolding = true }
                            .onDisappear { isHolding = false }
                    }
                    Image(systemName: isActive ? "stop.fill" : "play.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Color.white.opacity(isActive ? 1.0 : 0.85))
                        .offset(x: isActive ? 0 : 1)
                }
                .frame(width: 38, height: 38)

                VStack(alignment: .leading, spacing: 2) {
                    Text(isActive ? "MODO ACTIVO" : "ACTIVAR MODO")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                        .tracking(2.4)
                        .foregroundStyle(Color.white.opacity(isActive ? 1.0 : 0.95))
                    Text(isActive
                         ? "Toca para desactivar y limpiar"
                         : "Cuello · Nova Graffiti"
                    )
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.8)
                        .foregroundStyle(Color.white.opacity(0.42))
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                // Indicador a la derecha
                Circle()
                    .fill(isActive ? Color.white : Color.white.opacity(0.25))
                    .frame(width: 7, height: 7)
                    .shadow(color: isActive ? .white.opacity(0.6) : .clear, radius: 6)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: isActive
                                ? [Color(hex: 0x1F1F28), Color(hex: 0x0A0A10), Color(hex: 0x050508)]
                                : [Color(hex: 0x14141A), Color(hex: 0x08080C), Color(hex: 0x030305)],
                            startPoint: .top, endPoint: .bottom
                        )
                    )
            )
            // Reflejo esmalte piano arriba
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color.white.opacity(0.14), .clear],
                            startPoint: .top, endPoint: .center
                        )
                    )
                    .blendMode(.plusLighter)
                    .opacity(0.9)
                    .allowsHitTesting(false)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Color.white.opacity(isActive ? 0.22 : 0.1), lineWidth: 0.5)
            )
            .shadow(color: .black.opacity(0.95), radius: 22, x: 0, y: 14)
            .shadow(color: .black.opacity(0.6), radius: 4, x: 0, y: 2)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Hero card
// Monta el visor 3D real (rouk3d.html en WKWebView) — toda la interacción
// (chips, luna, holo gallery, selector de personaje, rotación) la pinta el HTML.

private struct NyxelHomeHeroCard: View {
    var body: some View {
        Hero3DWebView()
            .frame(maxWidth: .infinity)
            .frame(height: 540)
            .clipShape(RoundedRectangle(cornerRadius: NyxelRadius.lg, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: NyxelRadius.lg, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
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
