import SwiftUI

struct AimScreen: View {
    @State private var selectedZone: Zone = .pecho
    @State private var antenna: Bool = false
    @State private var showPatchDetail: Bool = false

    enum Zone: String, CaseIterable {
        case pecho = "Pecho", cuello = "Cuello", head = "Head", drag = "Drag"
        var icon: String {
            switch self {
            case .pecho:  return "figure.stand"
            case .cuello: return "figure.walk"
            case .head:   return "person.crop.circle"
            case .drag:   return "arrow.up.and.down"
            }
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                headerCopy
                characterStageCard
                sectionHeader(title: "ZONA DE PRECISIÓN", subtitle: "Selecciona el punto de impacto base")
                zoneGrid

                antennaToggle

                PreparationKnob(label: antenna ? "AIM + ANTENA" : "AIM")
                    .padding(.top, 12)

                infoCard
                Spacer().frame(height: 10)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
        }
    }

    private var headerCopy: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Ajusta la zona de apuntado y comprueba el estado del motor.")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(NyxelPalette.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                Image(systemName: "iphone")
                    .font(.system(size: 11))
                    .foregroundStyle(NyxelPalette.textMuted)
                Text("iPhone")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(NyxelPalette.textMuted)
                Text("·")
                    .foregroundStyle(NyxelPalette.textMuted)
                Text("iOS \(UIDevice.current.systemVersion)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(NyxelPalette.textMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var characterStageCard: some View {
        ZStack {
            // marco
            RoundedRectangle(cornerRadius: 20)
                .fill(NyxelPalette.surface.opacity(0.55))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(NyxelPalette.accent.opacity(0.35), lineWidth: 1)
                )
            BlueprintGrid(step: 18, color: NyxelPalette.accent.opacity(0.07))
                .mask(RoundedRectangle(cornerRadius: 20))

            // Scanline Canvas + corner HUD (patrón HoloArmView de Jarvis)
            ScanlineOverlay()
                .mask(RoundedRectangle(cornerRadius: 20))
            HUDCorners(color: NyxelPalette.accent, length: 18, inset: 10)
                .allowsHitTesting(false)

            // glow radial de fondo
            RadialGradient(
                colors: [NyxelPalette.accent.opacity(0.22), .clear],
                center: .center, startRadius: 10, endRadius: 170
            )
            .mask(RoundedRectangle(cornerRadius: 20))

            // personaje placeholder (motor NX)
            CharacterSilhouette()
                .frame(width: 170, height: 230)
                .padding(.vertical, 20)

            // órbita decorativa
            Circle()
                .stroke(NyxelPalette.accent.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                .frame(width: 280, height: 90)
                .rotationEffect(.degrees(-6))
                .scaleEffect(y: 0.35)
                .offset(y: -40)

            Circle()
                .stroke(NyxelPalette.accent.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [2, 5]))
                .frame(width: 300, height: 110)
                .scaleEffect(y: 0.4)
                .offset(y: 110)

            // labels flotantes de zonas + "balas mágicas"
            floatingZoneLabel("Cabeza",  active: selectedZone == .head,   at: CGPoint(x: 0.22, y: 0.13))
            floatingZoneLabel("Cuello",  active: selectedZone == .cuello, at: CGPoint(x: 0.82, y: 0.18))
            floatingZoneLabel("Drag",    active: selectedZone == .drag,   at: CGPoint(x: 0.85, y: 0.44))
            floatingZoneLabel("Pecho",   active: selectedZone == .pecho,  at: CGPoint(x: 0.15, y: 0.48))
            floatingZoneLabel("Balas mágicas", active: false, at: CGPoint(x: 0.78, y: 0.72))
            floatingZoneLabel("None",    active: false, at: CGPoint(x: 0.5, y: 0.82))

            // pills esquinas (3D LIVE · MOTOR NX)
            VStack {
                HStack {
                    cornerPill("cube.fill", "3D LIVE")
                    Spacer()
                    cornerPill("cpu.fill", "MOTOR NX")
                }
                Spacer()
                HStack(alignment: .bottom) {
                    outfitChip
                    Spacer()
                    shortcutsButton
                }
            }
            .padding(12)
        }
        .frame(height: 320)
    }

    private func cornerPill(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon).font(.system(size: 9, weight: .bold))
            Text(text).font(.system(size: 10, weight: .heavy, design: .monospaced)).tracking(1.5)
        }
        .foregroundStyle(NyxelPalette.accent)
        .padding(.horizontal, 9).padding(.vertical, 5)
        .overlay(Capsule().stroke(NyxelPalette.accent.opacity(0.6), lineWidth: 1))
        .background(NyxelPalette.accent.opacity(0.08))
        .clipShape(Capsule())
    }

    private var outfitChip: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.seal.fill").font(.system(size: 10)).foregroundStyle(NyxelPalette.success)
            Text("OUTFIT · NYXEL_FF")
                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                .tracking(1.5)
                .foregroundStyle(NyxelPalette.textPrimary)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(NyxelPalette.success.opacity(0.1))
        .overlay(Capsule().stroke(NyxelPalette.success.opacity(0.45), lineWidth: 1))
        .clipShape(Capsule())
    }

    private var shortcutsButton: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        } label: {
            VStack(spacing: 2) {
                Image(systemName: "arrow.up.right.square.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(.white)
                Text("ATAJOS")
                    .font(.system(size: 8, weight: .heavy, design: .monospaced))
                    .tracking(1.2)
                    .foregroundStyle(.white)
            }
            .padding(10)
            .background(NyxelPalette.accentDeep)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .shadow(color: NyxelPalette.accent.opacity(0.5), radius: 8)
        }
    }

    private func floatingZoneLabel(_ text: String, active: Bool, at rel: CGPoint) -> some View {
        GeometryReader { geo in
            HStack(spacing: 5) {
                ZStack {
                    Circle().fill(active ? NyxelPalette.accent : NyxelPalette.textMuted.opacity(0.4)).frame(width: 7, height: 7)
                    Circle().stroke(active ? NyxelPalette.accentHi : .clear, lineWidth: 1).frame(width: 13, height: 13)
                }
                Text(text)
                    .font(.system(size: 10, weight: active ? .heavy : .semibold))
                    .foregroundStyle(active ? NyxelPalette.textPrimary : NyxelPalette.textMuted)
            }
            .position(x: geo.size.width * rel.x, y: geo.size.height * rel.y)
        }
    }

    private func sectionHeader(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 8) {
                Rectangle().fill(NyxelPalette.accent).frame(width: 3, height: 14)
                Text(title)
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(3)
                    .foregroundStyle(NyxelPalette.textPrimary)
            }
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundStyle(NyxelPalette.textMuted)
                .padding(.leading, 11)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var zoneGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            ForEach(Zone.allCases, id: \.self) { z in zoneCell(z) }
        }
    }

    private func zoneCell(_ z: Zone) -> some View {
        let isSel = selectedZone == z
        return Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            withAnimation(.spring(response: 0.3)) { selectedZone = z }
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    HexagonShape()
                        .fill(isSel ? NyxelPalette.accent : NyxelPalette.surface)
                    HexagonShape()
                        .stroke(isSel ? NyxelPalette.accentHi : NyxelPalette.border, lineWidth: 1.5)
                        .shadow(color: isSel ? NyxelPalette.accent : .clear, radius: 10)
                    Image(systemName: z.icon)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(isSel ? NyxelPalette.deep : NyxelPalette.accent)
                }
                .frame(width: 58, height: 58)

                Text(z.rawValue.uppercased())
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(isSel ? NyxelPalette.accent : NyxelPalette.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(isSel ? NyxelPalette.accentSoft(0.09) : NyxelPalette.surface.opacity(0.55))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(isSel ? NyxelPalette.accent.opacity(0.45) : NyxelPalette.border, lineWidth: 1)
                    )
            )
        }
    }

    private var antennaToggle: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(antenna ? NyxelPalette.accent : NyxelPalette.surface)
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(antenna ? NyxelPalette.deep : NyxelPalette.textMuted)
            }
            .frame(width: 44, height: 44)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(antenna ? NyxelPalette.accent : NyxelPalette.border, lineWidth: 1)
            )

            VStack(alignment: .leading, spacing: 2) {
                Text("MÓDULO ANTENA")
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(NyxelPalette.textPrimary)
                Text(antenna ? "Combinado con zona seleccionada" : "Inyecta solo zona (sin antena)")
                    .font(.system(size: 10))
                    .foregroundStyle(NyxelPalette.textMuted)
            }
            Spacer()
            Toggle("", isOn: $antenna)
                .tint(NyxelPalette.accent)
                .labelsHidden()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(NyxelPalette.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(NyxelPalette.border, lineWidth: 1)
                )
        )
    }

    private var infoCard: some View {
        Button { showPatchDetail = true } label: {
            HStack(spacing: 10) {
                Image(systemName: "info.circle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(NyxelPalette.accent)
                Text("¿Cómo funciona el patch PREPARAR → ACTIVAR?")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(NyxelPalette.textSecondary)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 10))
                    .foregroundStyle(NyxelPalette.textMuted)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(NyxelPalette.surface.opacity(0.6))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(NyxelPalette.border, lineWidth: 1))
            )
        }
        .sheet(isPresented: $showPatchDetail) { PatchDetailSheet() }
    }
}

private struct PatchDetailSheet: View {
    @Environment(\.dismiss) var dismiss
    var body: some View {
        ZStack {
            NyxelPalette.deep.ignoresSafeArea()
            BlueprintGrid()
            VStack(alignment: .leading, spacing: 16) {
                Capsule().fill(NyxelPalette.textMuted).frame(width: 40, height: 4).frame(maxWidth: .infinity).padding(.top, 10)

                Text("MECÁNICA DEL PATCH")
                    .font(.system(size: 12, weight: .heavy, design: .monospaced))
                    .tracking(3)
                    .foregroundStyle(NyxelPalette.accent)

                step(num: 1, title: "PREPARAR",
                     body: "El paquete se construye en memoria. Cargamos el .bundle en RAM, descifiramos el delta y lo ponemos listo. **NADA se ha escrito al container de FF.**")

                step(num: 2, title: "AL 40% — ACTIVAR",
                     body: "La perilla se detiene en 40% esperando confirmación. Al pulsar ACTIVAR, el delta se vuelca al archivo del juego. Es el único punto donde se escribe disco.")

                step(num: 3, title: "DESACTIVAR",
                     body: "Restaura el archivo original desde el backup local. El juego queda idéntico al estado pre-parche.")

                Spacer()
                NyxelButton(title: "Entendido", action: { dismiss() })
            }
            .padding(18)
        }
        .presentationDetents([.medium, .large])
    }

    private func step(num: Int, title: String, body: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle().fill(NyxelPalette.accent).frame(width: 28, height: 28)
                Text("\(num)").font(.system(size: 13, weight: .heavy)).foregroundStyle(NyxelPalette.deep)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .tracking(2)
                    .foregroundStyle(NyxelPalette.accent)
                Text(body)
                    .font(.system(size: 12))
                    .foregroundStyle(NyxelPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
    }
}

/// Silueta placeholder del "personaje del motor NX". Se renderiza con gradientes
/// y SF Symbols — cuando tengamos el modelo 3D real del Ruok/Sakura de Nyxel,
/// cambiamos por un SceneKit view igual que hicimos en HOLO.
struct CharacterSilhouette: View {
    @State private var pulse: Bool = false

    var body: some View {
        ZStack {
            // aura azul
            Capsule()
                .fill(
                    LinearGradient(
                        colors: [NyxelPalette.accent.opacity(0.35), .clear],
                        startPoint: .top, endPoint: .bottom
                    )
                )
                .blur(radius: 18)
                .scaleEffect(pulse ? 1.05 : 0.95)
                .animation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true), value: pulse)

            // silueta
            Image(systemName: "figure.stand")
                .resizable()
                .scaledToFit()
                .foregroundStyle(
                    LinearGradient(
                        colors: [NyxelPalette.accentHi, NyxelPalette.accent, NyxelPalette.accentDeep],
                        startPoint: .top, endPoint: .bottom
                    )
                )
                .shadow(color: NyxelPalette.accent.opacity(0.7), radius: 20)

            // overlay vertical líneas
            VStack(spacing: 2) {
                ForEach(0..<40, id: \.self) { i in
                    Rectangle()
                        .fill(NyxelPalette.accent.opacity(Double.random(in: 0.0...0.25)))
                        .frame(height: 1)
                }
            }
            .mask(Image(systemName: "figure.stand").resizable().scaledToFit())
        }
        .onAppear { pulse = true }
    }
}
