import SwiftUI

/// OutfitScreen — lookup del UID de Free Fire para traer equipamiento,
/// estilo FFLinkSheet de Jarvis.
struct OutfitScreen: View {
    @State private var uid: String = ""
    @State private var region: String = "LATAM"
    @State private var status: Status = .idle
    @State private var preview: UID? = nil

    enum Status { case idle, loading, loaded, failed }

    struct UID {
        let nickname: String
        let level: Int
        let items: [Item]
        struct Item: Identifiable {
            let id = UUID()
            let name: String
            let rarity: String
            let icon: String
        }
    }

    private let regions = ["LATAM", "BR", "SAC", "EU", "NA", "IND"]

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                header

                uidLookupCard

                if let preview { previewCard(preview) }

                Spacer().frame(height: 20)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Rectangle().fill(NyxelPalette.accent).frame(width: 3, height: 14)
            Text("FREE FIRE OUTFIT")
                .font(.system(size: 11, weight: .heavy, design: .monospaced))
                .tracking(3)
                .foregroundStyle(NyxelPalette.textPrimary)
            Spacer()
        }
    }

    private var uidLookupCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("CONSULTA TU CUENTA")
                .font(.system(size: 10, weight: .heavy, design: .monospaced))
                .tracking(2)
                .foregroundStyle(NyxelPalette.textMuted)

            HStack(spacing: 10) {
                NyxelInput(placeholder: "UID de Free Fire", text: $uid, icon: "person.text.rectangle")
                Menu {
                    ForEach(regions, id: \.self) { r in
                        Button(r) { region = r }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(region)
                            .font(.system(size: 12, weight: .heavy, design: .monospaced))
                        Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
                    }
                    .foregroundStyle(NyxelPalette.deep)
                    .padding(.horizontal, 10).padding(.vertical, 10)
                    .background(NyxelPalette.accent)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                }
            }

            NyxelButton(
                title: status == .loading ? "CARGANDO..." : "CONSULTAR",
                icon: status == .loading ? nil : "magnifyingglass",
                isLoading: status == .loading,
                isEnabled: uid.count >= 6 && status != .loading,
                action: fetch
            )

            Text("Con tu UID cargamos el equipamiento de tu cuenta en el preview 3D. Si el servicio de Free Fire tarda demasiado en responder, puedes entrar sin outfit.")
                .font(.system(size: 10))
                .foregroundStyle(NyxelPalette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14).fill(NyxelPalette.surface)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(NyxelPalette.border, lineWidth: 1))
        )
    }

    private func previewCard(_ u: UID) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(u.nickname)
                        .font(.system(size: 18, weight: .heavy, design: .rounded))
                        .foregroundStyle(NyxelPalette.textPrimary)
                    Text("NIVEL \(u.level)  ·  \(region)")
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .tracking(2)
                        .foregroundStyle(NyxelPalette.accent)
                }
                Spacer()
                NyxelPill(text: "LIVE", icon: "wifi", color: NyxelPalette.success)
            }

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(u.items) { item in
                    VStack(spacing: 5) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 10).fill(NyxelPalette.surfaceHi)
                            Image(systemName: item.icon)
                                .font(.system(size: 20))
                                .foregroundStyle(NyxelPalette.accent)
                        }
                        .frame(height: 54)
                        Text(item.name)
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(NyxelPalette.textPrimary)
                            .lineLimit(1)
                        Text(item.rarity)
                            .font(.system(size: 8, weight: .heavy, design: .monospaced))
                            .foregroundStyle(NyxelPalette.textMuted)
                    }
                }
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 14).fill(NyxelPalette.surface)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(NyxelPalette.accent.opacity(0.35), lineWidth: 1))
        )
    }

    private func fetch() {
        status = .loading
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
            preview = UID(
                nickname: "DAVIZIN_FF",
                level: 72,
                items: [
                    .init(name: "Camisa Sakura",      rarity: "ÉPICO",   icon: "tshirt.fill"),
                    .init(name: "Pants Verano",       rarity: "RARO",    icon: "figure.walk"),
                    .init(name: "Casco MP5",          rarity: "ÉPICO",   icon: "shield.fill"),
                    .init(name: "Bota Cromada",       rarity: "RARO",    icon: "shoe.fill"),
                    .init(name: "Guante Kevlar",      rarity: "ELITE",   icon: "hand.raised.fill"),
                    .init(name: "Mochila Legacy",     rarity: "MÍTICO",  icon: "backpack.fill"),
                ]
            )
            status = .loaded
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }
}
