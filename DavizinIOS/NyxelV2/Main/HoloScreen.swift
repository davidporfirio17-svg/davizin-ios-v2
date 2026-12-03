import SwiftUI
import SceneKit

/// HoloScreen — rediseñada estilo "Holo Arma" de Jarvis.
/// Layout: header con LAB/SERVER pills · preview card grande · ARTE/JUEGO
/// cards · radio NORMAL/MÁX · grid de artes holo con thumbnails nombrados.
struct HoloScreen: View {
    @State private var selected: Int = 0
    @State private var server: Server = .normal
    @State private var isPrepared: Bool = false

    enum Server: String, CaseIterable {
        case normal = "NORMAL", max = "MÁX"
        var subtitle: String {
            switch self {
            case .normal: return "Servidor normal"
            case .max:    return "Servidor máximo"
            }
        }
    }

    private var holos: [MockData.Mode] {
        // Metemos el "Ninguno" como primer slot
        var list = MockData.modes.filter { $0.category == .hologram }
        return list
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                topBar
                titleBlock
                if isPrepared { lockedBanner }

                previewSection
                summaryRow
                appliedPill

                juegoSection
                arteGridSection

                Spacer().frame(height: 18)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
        }
    }

    // MARK: top

    private var topBar: some View {
        HStack {
            HStack(spacing: 6) {
                Circle().fill(NyxelPalette.danger).frame(width: 6, height: 6)
                Text("HOLO LAB")
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(NyxelPalette.danger)
            }
            Spacer()
            HStack(spacing: 5) {
                Image(systemName: "wifi").font(.system(size: 9, weight: .bold))
                Text("SERVER")
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .tracking(2)
            }
            .foregroundStyle(NyxelPalette.success)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(NyxelPalette.success.opacity(0.1))
            .overlay(Capsule().stroke(NyxelPalette.success.opacity(0.4), lineWidth: 1))
            .clipShape(Capsule())
        }
    }

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Holo Arma")
                .font(.system(size: 30, weight: .heavy, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
            Text("Selecciona el arte y el servidor de destino.")
                .font(.system(size: 13))
                .foregroundStyle(NyxelPalette.textSecondary)
        }
    }

    private var lockedBanner: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "lock.fill").foregroundStyle(NyxelPalette.warning)
            Text("Opciones bloqueadas: descarta la preparación o desactiva para cambiarlas.")
                .font(.system(size: 11))
                .foregroundStyle(NyxelPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(NyxelPalette.warning.opacity(0.08))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(NyxelPalette.warning.opacity(0.35), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 10))
    }

    // MARK: preview

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                HStack(spacing: 6) {
                    Rectangle().fill(NyxelPalette.danger).frame(width: 3, height: 12)
                    Text("VISTA PREVIA")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .tracking(2)
                        .foregroundStyle(NyxelPalette.textPrimary)
                }
                Spacer()
                Text(holos[selected].name.uppercased())
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(NyxelPalette.success)
            }

            ZStack {
                RoundedRectangle(cornerRadius: 18)
                    .fill(NyxelPalette.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18)
                            .stroke(NyxelPalette.danger.opacity(0.5), lineWidth: 1)
                    )

                BlueprintGrid(step: 20, color: NyxelPalette.accent.opacity(0.06))
                    .mask(RoundedRectangle(cornerRadius: 18))

                // Scanline + HUD corners (patrón previewCard de Jarvis HoloArmView)
                ScanlineOverlay(tint: colorsFor(holos[selected]).first ?? NyxelPalette.accent)
                    .mask(RoundedRectangle(cornerRadius: 18))
                HUDCorners(
                    color: colorsFor(holos[selected]).first ?? NyxelPalette.accent,
                    length: 18, inset: 10
                )
                .allowsHitTesting(false)

                // Esquina top-left mini tag
                VStack {
                    HStack {
                        Text("ESTUDIO NYX  ·  HOLO LAB")
                            .font(.system(size: 8, weight: .heavy, design: .monospaced))
                            .tracking(1.5)
                            .foregroundStyle(NyxelPalette.textMuted)
                        Spacer()
                        Text(holos[selected].name.uppercased())
                            .font(.system(size: 9, weight: .heavy, design: .monospaced))
                            .tracking(1.5)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Color.black.opacity(0.4))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(.white.opacity(0.3), lineWidth: 1))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    Spacer()

                    HStack {
                        Text("PREVIEW")
                            .font(.system(size: 9, weight: .heavy, design: .monospaced))
                            .tracking(1.5)
                            .foregroundStyle(NyxelPalette.textMuted)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(NyxelPalette.textMuted.opacity(0.3), lineWidth: 1))
                        Spacer()
                        Text("Aplicado en el servidor")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(NyxelPalette.textSecondary)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(Color.black.opacity(0.4))
                            .overlay(RoundedRectangle(cornerRadius: 6).stroke(NyxelPalette.textMuted.opacity(0.3), lineWidth: 1))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                }
                .padding(12)

                // El arma holográfica estilizada
                WeaponHoloRender(colors: colorsFor(holos[selected]))
                    .frame(height: 170)
                    .padding(.horizontal, 30)
            }
            .frame(height: 260)
        }
    }

    private var summaryRow: some View {
        HStack(spacing: 10) {
            labeledCard(label: "ARTE", value: holos[selected].name.uppercased())
            labeledCard(label: "JUEGO", value: server.rawValue)
        }
    }

    private func labeledCard(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 9, weight: .heavy, design: .monospaced))
                .tracking(1.5)
                .foregroundStyle(NyxelPalette.textMuted)
            Text(value)
                .font(.system(size: 15, weight: .heavy, design: .rounded))
                .foregroundStyle(NyxelPalette.textPrimary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12).fill(NyxelPalette.surface)
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(NyxelPalette.border, lineWidth: 1))
        )
    }

    private var appliedPill: some View {
        HStack(spacing: 6) {
            Circle().fill(NyxelPalette.success).frame(width: 7, height: 7)
                .shadow(color: NyxelPalette.success, radius: 5)
            Text("Aplicado en el servidor")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(NyxelPalette.textPrimary)
        }
    }

    // MARK: JUEGO (NORMAL / MÁX)

    private var juegoSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Rectangle().fill(NyxelPalette.danger).frame(width: 3, height: 12)
                Text("JUEGO")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(NyxelPalette.textPrimary)
            }
            HStack(spacing: 10) {
                ForEach(Server.allCases, id: \.self) { s in
                    serverOption(s)
                }
            }
        }
    }

    private func serverOption(_ s: Server) -> some View {
        let active = server == s
        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.spring(response: 0.3)) { server = s }
        } label: {
            HStack(spacing: 10) {
                ZStack {
                    Circle().stroke(active ? NyxelPalette.accent : NyxelPalette.textMuted, lineWidth: 1.5).frame(width: 18, height: 18)
                    if active { Circle().fill(NyxelPalette.accent).frame(width: 9, height: 9) }
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(s.rawValue)
                        .font(.system(size: 13, weight: .heavy, design: .monospaced))
                        .tracking(1.5)
                        .foregroundStyle(NyxelPalette.textPrimary)
                    Text(s.subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(NyxelPalette.textMuted)
                }
                Spacer()
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(NyxelPalette.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(active ? NyxelPalette.accent.opacity(0.5) : NyxelPalette.border, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: Grid de artes holo

    private var arteGridSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Rectangle().fill(NyxelPalette.danger).frame(width: 3, height: 12)
                Text("ARTE HOLO")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(NyxelPalette.textPrimary)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                // Slot "NINGUNO"
                arteCell(name: "NINGUNO", index: -1, colors: [NyxelPalette.surfaceHi, NyxelPalette.surface], selected: false, placeholder: true)
                ForEach(Array(holos.enumerated()), id: \.offset) { (i, h) in
                    arteCell(
                        name: holoDisplayName(h).uppercased(),
                        index: i,
                        colors: colorsFor(h),
                        selected: i == selected
                    )
                }
            }
        }
    }

    private func arteCell(name: String, index: Int, colors: [Color], selected: Bool, placeholder: Bool = false) -> some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            if index >= 0 {
                withAnimation(.spring(response: 0.3)) { self.selected = index }
            }
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                ZStack {
                    if placeholder {
                        RoundedRectangle(cornerRadius: 12).fill(NyxelPalette.surfaceHi)
                        Image(systemName: "nosign")
                            .font(.system(size: 26))
                            .foregroundStyle(NyxelPalette.textMuted)
                    } else {
                        RoundedRectangle(cornerRadius: 12)
                            .fill(
                                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                            )
                        RoundedRectangle(cornerRadius: 12).fill(.black.opacity(0.2))
                        WeaponHoloRender(colors: colors)
                            .padding(8)
                    }
                    if selected {
                        VStack {
                            HStack {
                                Spacer()
                                ZStack {
                                    Circle().fill(NyxelPalette.danger).frame(width: 18, height: 18)
                                    Image(systemName: "checkmark").font(.system(size: 10, weight: .black)).foregroundStyle(.white)
                                }
                                .padding(6)
                            }
                            Spacer()
                        }
                    }
                }
                .frame(height: 100)

                Text(name)
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(1.2)
                    .foregroundStyle(NyxelPalette.textPrimary)
                    .padding(.top, 6)
                    .padding(.horizontal, 2)
            }
            .padding(6)
            .background(
                RoundedRectangle(cornerRadius: 14).fill(NyxelPalette.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(selected ? NyxelPalette.success.opacity(0.55) : NyxelPalette.border, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(.plain)
        .disabled(placeholder)
    }

    // MARK: utils

    private func colorsFor(_ h: MockData.Mode) -> [Color] {
        switch h.id {
        case "holo-rgb": return [Color(hex: 0xFF0088), Color(hex: 0x8800FF), Color(hex: 0x00D4FF)]
        case "holo-wz":  return [Color(hex: 0xFFB800), Color(hex: 0xFF5500), Color(hex: 0x880033)]
        case "holo-jay": return [Color(hex: 0x00FF88), Color(hex: 0x00D4FF), Color(hex: 0x0088CC)]
        default:         return [NyxelPalette.accent, NyxelPalette.accentDeep]
        }
    }

    private func holoDisplayName(_ h: MockData.Mode) -> String {
        switch h.id {
        case "holo-rgb": return "HOLO RGB"
        case "holo-wz":  return "HOLO FUEGO"
        case "holo-jay": return "HOLO JADE"
        default:         return "HOLO \(h.name)"
        }
    }
}

/// Render estilizado de un arma holográfica para el preview + thumbnails.
/// SF Symbols + gradientes — cuando tengamos mesh real, se reemplaza.
struct WeaponHoloRender: View {
    let colors: [Color]
    @State private var shimmer: Bool = false

    var body: some View {
        ZStack {
            // glow de fondo
            Ellipse()
                .fill(
                    RadialGradient(
                        colors: [colors.first?.opacity(0.5) ?? .clear, .clear],
                        center: .center, startRadius: 5, endRadius: 100
                    )
                )
                .blur(radius: 10)

            // arma
            Image(systemName: "shippingbox.and.arrow.backward.fill")
                .resizable()
                .scaledToFit()
                .opacity(0) // ocultamos y usamos otra
            Image(systemName: "paperplane.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(
                    LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
                )
                .rotationEffect(.degrees(-10))
                .shadow(color: (colors.first ?? .white).opacity(0.7), radius: 14)

            // shimmer sweep
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.clear, .white.opacity(0.18), .clear],
                        startPoint: .leading, endPoint: .trailing
                    )
                )
                .rotationEffect(.degrees(25))
                .frame(width: 40)
                .offset(x: shimmer ? 120 : -120)
                .mask(Image(systemName: "paperplane.fill").resizable().scaledToFit().rotationEffect(.degrees(-10)))
                .animation(.easeInOut(duration: 2.2).repeatForever(autoreverses: false), value: shimmer)
        }
        .onAppear { shimmer = true }
    }
}
