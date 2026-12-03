import SwiftUI

struct ReadyView: View {
    let onNext: () -> Void
    @EnvironmentObject var session: NyxelSession
    @State private var showCheck: Bool = false

    var body: some View {
        VStack(spacing: NyxelSpacing.xl) {
            Spacer()

            ZStack {
                ForEach(0..<3) { i in
                    Circle()
                        .stroke(NyxelPalette.success.opacity(0.4 - Double(i) * 0.1), lineWidth: 2)
                        .frame(width: CGFloat(140 + i * 50), height: CGFloat(140 + i * 50))
                        .scaleEffect(showCheck ? 1.0 : 0.6)
                        .opacity(showCheck ? 1.0 : 0.0)
                        .animation(.easeOut(duration: 0.8).delay(Double(i) * 0.15), value: showCheck)
                }
                Circle()
                    .fill(NyxelPalette.success)
                    .frame(width: 120, height: 120)
                    .shadow(color: NyxelPalette.success, radius: 30)
                    .scaleEffect(showCheck ? 1.0 : 0.3)
                    .animation(.spring(response: 0.6, dampingFraction: 0.6), value: showCheck)
                Image(systemName: "checkmark")
                    .font(.system(size: 60, weight: .heavy))
                    .foregroundStyle(NyxelPalette.deep)
                    .opacity(showCheck ? 1.0 : 0.0)
                    .animation(.easeIn(duration: 0.3).delay(0.3), value: showCheck)
            }

            VStack(spacing: NyxelSpacing.md) {
                Text("¡Todo listo!")
                    .font(NyxelType.display)
                    .foregroundStyle(NyxelPalette.textPrimary)
                Text("Nyxel External está configurado y vinculado a tu iPhone.")
                    .font(NyxelType.subtitle)
                    .foregroundStyle(NyxelPalette.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, NyxelSpacing.xl)
            }

            Spacer()

            GlassCard {
                HStack(spacing: NyxelSpacing.md) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Nivel de acceso")
                            .font(NyxelType.caption)
                            .foregroundStyle(NyxelPalette.textMuted)
                        Text(session.tier.displayName.uppercased())
                            .font(NyxelType.sectionTitle)
                            .foregroundStyle(session.tier.color)
                    }
                    Spacer()
                    Image(systemName: tierIcon)
                        .font(.system(size: 36))
                        .foregroundStyle(session.tier.color)
                        .shadow(color: session.tier.color, radius: 12)
                }
            }
            .padding(.horizontal, NyxelSpacing.xl)

            NyxelButton(title: "Abrir Nyxel", icon: "sparkles", action: onNext)
                .padding(.horizontal, NyxelSpacing.xl)
                .padding(.bottom, NyxelSpacing.xxl)
        }
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                showCheck = true
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
        }
    }

    private var tierIcon: String {
        switch session.tier {
        case .basic:    return "star"
        case .pro:      return "star.fill"
        case .reseller: return "crown"
        case .owner:    return "crown.fill"
        }
    }
}
