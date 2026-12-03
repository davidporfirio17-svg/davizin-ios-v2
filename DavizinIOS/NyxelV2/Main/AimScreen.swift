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
            VStack(spacing: 22) {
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
