import SwiftUI

// NyxelHome — port fiel al home del Kernal (post-login MainViewController).
// Secciones derivadas de candidate-native/*.m:
//   - KernalMenuIOS27R68.m         (menu overflow: Actualizar datos, Cambiar Player ID,
//                                    Agregar accesos rapidos, Cerrar sesion; label "Opciones de KERNAL")
//   - KernalCharacter-r28.m        (AVATAR / BANNER / HEAD / TOP / PANTS / SHOES,
//                                    "Introduce tu Player ID", "Consultando jugador…")
//   - KernalStatsR28.m             (toggle BR/DE, 4 anillos, REPORTE GENERAL, SAFE/BAN)
//   - KernalRecargasR29.m          (RECARGA, "Confirmar recarga", "Conectando Recarga…")
//   - KernalHistoryViewR28.m       (HISTORIAL REAL, VALORES ACTUALES, LECTURA ACTUAL)
// Traducido a negro + cyan electrico. Labels verbatim; marca KERNAL -> NYXEL.
//
// Reglas de layout (no negociables):
//   SIN GeometryReader, SIN .frame(width:), SIN .clipped(), SIN modales, SIN .offset(x:),
//   padding horizontal simetrico, frame(maxWidth:.infinity,...) ANTES de .padding,
//   sombras <= 12, grids con GridItem(.flexible()).

struct NyxelHome: View {
    var onLogout: () -> Void = {}

    @State private var statsMode: StatsMode = .de
    @State private var playerIDText: String = "2832914507"
    @State private var lastAction: String = ""

    enum StatsMode: String, CaseIterable, Identifiable {
        case de, br
        var id: String { rawValue }
        var short: String { self == .de ? "DE" : "BR" }
        var header: String { self == .de ? "DE-CLASIFICATORIA" : "BR-CLASIFICATORIA" }
        var report: String { self == .de ? "REPORTE GENERAL · DE" : "REPORTE GENERAL · BR" }
        var ringTitles: [String] {
            self == .de
                ? ["HEADSHOT %", "MVP", "TRC", "WIN"]
                : ["HEADSHOT KILLS %", "WIN", "DAÑO PROMEDIO", "SUPERVIVENCIA"]
        }
    }

    var body: some View {
        ZStack {
            NyxelBackground()

            ScrollView(showsIndicators: false) {
                VStack(spacing: 18) {
                    NyxelHomeAppBar(onLogout: onLogout,
                                    onAction: { lastAction = $0 })
                    NyxelHomePlayerIDCard(playerID: $playerIDText,
                                          onUse: { lastAction = "Usar este ID" },
                                          onPaste: { lastAction = "Pegar ID del jugador" },
                                          onUpdate: { lastAction = "Actualizar datos" })
                    NyxelHomeCharacterCard()
                    NyxelHomeStatsCard(mode: $statsMode)
                    NyxelHomeHistoryCard()
                    NyxelHomeRecargaCard(onConfirm: { lastAction = "Confirmar recarga" })
                    NyxelHomeFooter()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 18)
                .frame(maxWidth: .infinity)
            }
        }
    }
}

// MARK: - Top bar
// Replica del header "Opciones de KERNAL" (KernalMenuIOS27R68.m).
// Logo + nombre + boton ellipsis con menu overflow.

private struct NyxelHomeAppBar: View {
    var onLogout: () -> Void
    var onAction: (String) -> Void

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(NyxelPalette.accentSoft(0.16))
                Circle()
                    .stroke(NyxelPalette.accent.opacity(0.7), lineWidth: 1)
                Image(systemName: "bolt.horizontal.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(NyxelPalette.accent)
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 2) {
                Text("NYXEL")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .tracking(2.5)
                    .foregroundStyle(NyxelPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("FREE FIRE · ios27")
                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                    .tracking(1.4)
                    .foregroundStyle(NyxelPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Menu {
                Button {
                    onAction("Actualizar datos")
                } label: {
                    Label("Actualizar datos", systemImage: "arrow.clockwise")
                }
                Button {
                    onAction("Buscar actualizacion")
                } label: {
                    Label("Buscar actualización", systemImage: "square.and.arrow.down")
                }
                Button {
                    onAction("Cambiar Player ID")
                } label: {
                    Label("Cambiar Player ID", systemImage: "person.crop.circle")
                }
                Button {
                    onAction("Agregar accesos rapidos")
                } label: {
                    Label("Agregar accesos rápidos", systemImage: "square.grid.2x2")
                }
                Divider()
                Button(role: .destructive) {
                    onLogout()
                } label: {
                    Label("Cerrar sesión", systemImage: "rectangle.portrait.and.arrow.right")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(NyxelPalette.textSecondary)
                    .padding(10)
                    .background(Circle().fill(NyxelPalette.surfaceHi))
                    .overlay(Circle().stroke(NyxelPalette.border, lineWidth: 1))
            }
            .accessibilityLabel("Opciones de NYXEL")
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }
}

// MARK: - Player ID card (Hero)
// "ID del jugador" + banner con el ID; "Consulta tu perfil, ropa y estadisticas..."
// derivado de KernalMenuIOS27R68.m (overflow menu) + Kernal strings "Escribe tu Player ID",
// "Pegar ID del jugador", "Usar este ID", "Consulta tu perfil, ropa y estadísticas con el ID de tu cuenta."

private struct NyxelHomePlayerIDCard: View {
    @Binding var playerID: String
    var onUse: () -> Void
    var onPaste: () -> Void
    var onUpdate: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Image(systemName: "person.crop.circle.badge.checkmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(NyxelPalette.accent)
                Text("ID DEL JUGADOR")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(NyxelPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                Text("FREE FIRE")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.4)
                    .foregroundStyle(NyxelPalette.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(NyxelPalette.accentSoft(0.14))
                    )
                    .overlay(
                        Capsule().stroke(NyxelPalette.accent.opacity(0.4), lineWidth: 1)
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Big ID pill
            HStack(spacing: 10) {
                Image(systemName: "number")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(NyxelPalette.accent)
                Text(playerID.isEmpty ? "Introduce tu Player ID" : playerID)
                    .font(.system(size: 22, weight: .bold, design: .monospaced))
                    .foregroundStyle(NyxelPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: NyxelRadius.md)
                    .fill(NyxelPalette.deep.opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: NyxelRadius.md)
                    .stroke(NyxelPalette.accent.opacity(0.35), lineWidth: 1)
            )

            Text("Consulta tu perfil, ropa y estadísticas con el ID de tu cuenta.")
                .font(.system(size: 12))
                .foregroundStyle(NyxelPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            // Buttons row
            HStack(spacing: 8) {
                Button(action: onUpdate) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11, weight: .bold))
                        Text("Actualizar datos")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    .foregroundStyle(NyxelPalette.deep)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: NyxelRadius.md)
                            .fill(NyxelPalette.accent)
                    )
                }
                .buttonStyle(.plain)

                Button(action: onPaste) {
                    HStack(spacing: 6) {
                        Image(systemName: "doc.on.clipboard")
                            .font(.system(size: 11, weight: .bold))
                        Text("Pegar")
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                    .foregroundStyle(NyxelPalette.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: NyxelRadius.md)
                            .fill(NyxelPalette.surfaceHi)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: NyxelRadius.md)
                            .stroke(NyxelPalette.accent.opacity(0.45), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, alignment: .center)

            // Status chips (SAFE / Sin ban reportado, UDID verificado)
            HStack(spacing: 6) {
                NyxelHomeChip(icon: "checkmark.shield.fill",
                              text: "SAFE",
                              tone: .accent)
                NyxelHomeChip(icon: "checkmark.seal.fill",
                              text: "Sin ban reportado",
                              tone: .accent)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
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
                .stroke(
                    LinearGradient(
                        colors: [NyxelPalette.accent.opacity(0.65),
                                 NyxelPalette.accent.opacity(0.12)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: NyxelPalette.accent.opacity(0.18), radius: 10, x: 0, y: 0)
    }
}

// MARK: - Character / Avatar card
// Kernal 3D character con segmentos AVATAR / BANNER y nodos HEAD / TOP / PANTS / SHOES.
// Fuente: KernalCharacter-r28.m

private struct NyxelHomeCharacterCard: View {
    @State private var segment: Int = 0  // 0 = AVATAR, 1 = BANNER

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text("PERSONAJE 3D")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(NyxelPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                Text("Consultando jugador…")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(NyxelPalette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Segment AVATAR / BANNER
            HStack(spacing: 0) {
                segmentButton(title: "AVATAR", index: 0)
                segmentButton(title: "BANNER", index: 1)
            }
            .padding(4)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: NyxelRadius.md)
                    .fill(NyxelPalette.deep.opacity(0.6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: NyxelRadius.md)
                    .stroke(NyxelPalette.border, lineWidth: 1)
            )

            // 3D preview area
            ZStack {
                LinearGradient(
                    colors: [NyxelPalette.accentSoft(0.22),
                             NyxelPalette.accentDeep.opacity(0.10),
                             .clear],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                VStack(spacing: 6) {
                    Image(systemName: segment == 0 ? "figure.stand" : "rectangle.portrait.fill")
                        .font(.system(size: segment == 0 ? 72 : 60, weight: .light))
                        .foregroundStyle(NyxelPalette.accent)
                        .shadow(color: NyxelPalette.accent.opacity(0.5), radius: 10, x: 0, y: 0)
                    Text(segment == 0 ? "Preparando personaje 3D" : "Esperando confirmación del Player ID")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(NyxelPalette.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, alignment: .center)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 180)
            .background(
                RoundedRectangle(cornerRadius: NyxelRadius.md)
                    .fill(NyxelPalette.deep.opacity(0.6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: NyxelRadius.md)
                    .stroke(NyxelPalette.accent.opacity(0.28), lineWidth: 1)
            )

            // Clothing slots: HEAD / TOP / PANTS / SHOES
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 8),
                          GridItem(.flexible(), spacing: 8),
                          GridItem(.flexible(), spacing: 8),
                          GridItem(.flexible(), spacing: 8)],
                spacing: 8
            ) {
                slotTile(icon: "circle.hexagongrid.fill", label: "HEAD")
                slotTile(icon: "tshirt.fill",             label: "TOP")
                slotTile(icon: "rectangle.portrait",      label: "PANTS")
                slotTile(icon: "shoeprints.fill",         label: "SHOES")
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

    private func segmentButton(title: String, index: Int) -> some View {
        Button {
            segment = index
        } label: {
            Text(title)
                .font(.system(size: 11, weight: .bold, design: .rounded))
                .tracking(1.4)
                .foregroundStyle(segment == index ? NyxelPalette.deep : NyxelPalette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: NyxelRadius.sm)
                        .fill(segment == index ? NyxelPalette.accent : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }

    private func slotTile(icon: String, label: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(NyxelPalette.accent)
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(NyxelPalette.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .frame(height: 68)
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

// MARK: - Stats card
// Toggle DE/BR + 4 anillos + 6 valores + chip SAFE. Fuente: KernalStatsR28.m

private struct NyxelHomeStatsCard: View {
    @Binding var mode: NyxelHome.StatsMode

    private var ringValues: [Double] {
        mode == .de
            ? [0.62, 0.18, 0.44, 0.51]   // HS%, MVP, TRC, WIN
            : [0.38, 0.47, 0.72, 0.58]   // HSK%, WIN, DAÑO, SUPERV
    }

    private var ringTexts: [String] {
        mode == .de
            ? ["62.14%", "18.02%", "44.70%", "51.03%"]
            : ["38.11%", "47.26%", "352.10", "08:42"]
    }

    private var reportValues: [(String, String)] {
        [
            ("PARTIDAS", "1,284"),
            ("WINS",     "655"),
            ("KILLS",    "9,812"),
            ("K/D",      "3.14"),
            ("HS %",     "62.14%"),
            ("DAÑO",     "487.22")
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Text(mode.header)
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(NyxelPalette.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                Text("Guardado · 00:42")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(NyxelPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Mode toggle
            HStack(spacing: 0) {
                modeButton(.de)
                modeButton(.br)
            }
            .padding(4)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: NyxelRadius.md)
                    .fill(NyxelPalette.deep.opacity(0.6))
            )
            .overlay(
                RoundedRectangle(cornerRadius: NyxelRadius.md)
                    .stroke(NyxelPalette.border, lineWidth: 1)
            )

            // 4 ring metrics
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 10),
                          GridItem(.flexible(), spacing: 10),
                          GridItem(.flexible(), spacing: 10),
                          GridItem(.flexible(), spacing: 10)],
                spacing: 10
            ) {
                ForEach(0..<4, id: \.self) { i in
                    ringTile(title: mode.ringTitles[i],
                             value: ringTexts[i],
                             progress: ringValues[i])
                }
            }
            .frame(maxWidth: .infinity)

            // Report header
            HStack(spacing: 8) {
                Text(mode.report)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.4)
                    .foregroundStyle(NyxelPalette.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                HStack(spacing: 4) {
                    Circle()
                        .fill(NyxelPalette.success)
                        .frame(width: 6, height: 6)
                    Text("SAFE")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(NyxelPalette.success)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // 6 report values grid (2 columns x 3 rows)
            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 10),
                          GridItem(.flexible(), spacing: 10),
                          GridItem(.flexible(), spacing: 10)],
                spacing: 8
            ) {
                ForEach(reportValues.indices, id: \.self) { i in
                    reportCell(label: reportValues[i].0, value: reportValues[i].1)
                }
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

    private func modeButton(_ m: NyxelHome.StatsMode) -> some View {
        Button { mode = m } label: {
            Text(m == .de ? "DE-CLASIFICATORIA" : "BR-CLASIFICATORIA")
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .tracking(1.3)
                .foregroundStyle(mode == m ? NyxelPalette.deep : NyxelPalette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .padding(.vertical, 8)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: NyxelRadius.sm)
                        .fill(mode == m ? NyxelPalette.accent : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }

    private func ringTile(title: String, value: String, progress: Double) -> some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .stroke(NyxelPalette.deep.opacity(0.9), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: CGFloat(progress))
                    .stroke(
                        NyxelPalette.accent,
                        style: StrokeStyle(lineWidth: 5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                Text(value)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundStyle(NyxelPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .frame(height: 58)
            Text(title)
                .font(.system(size: 8, weight: .bold, design: .rounded))
                .tracking(1.0)
                .foregroundStyle(NyxelPalette.textMuted)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: NyxelRadius.sm)
                .fill(NyxelPalette.surfaceHi)
        )
    }

    private func reportCell(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 8, weight: .bold, design: .rounded))
                .tracking(1.1)
                .foregroundStyle(NyxelPalette.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(value)
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: NyxelRadius.sm)
                .fill(NyxelPalette.surfaceHi)
        )
    }
}

// MARK: - Historial real card
// Fuente: KernalHistoryViewR28.m -> HISTORIAL REAL, VALORES ACTUALES, LECTURA ACTUAL

private struct NyxelHomeHistoryCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(NyxelPalette.accent)
                Text("HISTORIAL REAL")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(1.6)
                    .foregroundStyle(NyxelPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                Text("VALORES ACTUALES")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(NyxelPalette.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text("LECTURA ACTUAL · HISTORIAL NO DISPONIBLE")
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(NyxelPalette.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text("CURVA PREDETERMINADA · DEMO")
                .font(.system(size: 9, weight: .semibold, design: .rounded))
                .tracking(1.2)
                .foregroundStyle(NyxelPalette.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, alignment: .leading)

            // Mini sparkline placeholder
            miniCurve
                .frame(maxWidth: .infinity)
                .frame(height: 44)

            HStack(spacing: 8) {
                Text("Tiempo de este ID en NYXEL")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(NyxelPalette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Spacer(minLength: 0)
                Text("3 DÍAS")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(NyxelPalette.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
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

    private var miniCurve: some View {
        ZStack {
            RoundedRectangle(cornerRadius: NyxelRadius.sm)
                .fill(NyxelPalette.deep.opacity(0.6))
            // Simple path approximation using a series of bars
            HStack(alignment: .bottom, spacing: 3) {
                ForEach(0..<24, id: \.self) { i in
                    let h = CGFloat(10 + ((i * 13) % 22))
                    RoundedRectangle(cornerRadius: 1)
                        .fill(NyxelPalette.accent.opacity(0.55))
                        .frame(height: h)
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }
}

// MARK: - Recarga card
// Fuente: KernalRecargasR29.m -> "RECARGA", "Confirmar recarga", "Conectando Recarga…"

private struct NyxelHomeRecargaCard: View {
    var onConfirm: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "creditcard.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(NyxelPalette.accent)
                Text("RECARGA")
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .tracking(2.0)
                    .foregroundStyle(NyxelPalette.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                Spacer(minLength: 0)
                Text("DISPONIBLE")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .tracking(1.2)
                    .foregroundStyle(NyxelPalette.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        Capsule().fill(NyxelPalette.accentSoft(0.14))
                    )
                    .overlay(
                        Capsule().stroke(NyxelPalette.accent.opacity(0.4), lineWidth: 1)
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text("Conectando Recarga… listo para tu próximo pedido.")
                .font(.system(size: 12))
                .foregroundStyle(NyxelPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: onConfirm) {
                HStack(spacing: 6) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text("Confirmar recarga")
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .foregroundStyle(NyxelPalette.deep)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: NyxelRadius.md)
                        .fill(NyxelPalette.accent)
                )
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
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
}

// MARK: - Footer

private struct NyxelHomeFooter: View {
    var body: some View {
        VStack(spacing: 4) {
            Text("NYXEL · v2.0.0 (\(buildNumber)) · motor NX-v2")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(NyxelPalette.textDisabled)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, alignment: .center)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.top, 4)
    }

    private var buildNumber: String {
        (Bundle.main.object(forInfoDictionaryKey: "NyxelBuildNumber") as? String) ?? "dev"
    }
}

// MARK: - Shared chip

private struct NyxelHomeChip: View {
    enum Tone { case accent, success }
    var icon: String
    var text: String
    var tone: Tone

    var body: some View {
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
        .background(
            RoundedRectangle(cornerRadius: 999)
                .fill(fg.opacity(0.12))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 999)
                .stroke(fg.opacity(0.35), lineWidth: 1)
        )
    }
}
