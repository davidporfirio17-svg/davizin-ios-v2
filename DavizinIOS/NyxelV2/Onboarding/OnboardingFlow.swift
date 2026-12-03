import SwiftUI

/// Flujo de onboarding — 5 pantallas, swipeable con un paginador custom.
struct OnboardingFlow: View {
    @EnvironmentObject var session: NyxelSession
    @State private var step: Int = 0

    private let totalSteps = 5

    var body: some View {
        ZStack {
            NyxelBackground()
            VStack(spacing: 0) {
                progressBar
                    .padding(.horizontal, NyxelSpacing.xl)
                    .padding(.top, NyxelSpacing.lg)

                content
                    .transition(.asymmetric(
                        insertion: .move(edge: .trailing).combined(with: .opacity),
                        removal:   .move(edge: .leading).combined(with: .opacity)
                    ))
            }
        }
    }

    private var progressBar: some View {
        HStack(spacing: 6) {
            ForEach(0..<totalSteps, id: \.self) { i in
                Capsule()
                    .fill(i <= step ? NyxelPalette.accent : NyxelPalette.border)
                    .frame(height: 3)
                    .animation(.easeInOut(duration: 0.25), value: step)
            }
        }
    }

    @ViewBuilder private var content: some View {
        switch step {
        case 0: WelcomeView(onNext: next)
        case 1: DeviceInfoView(onNext: next)
        case 2: LicenseView(onNext: next)
        case 3: SecureEnclaveView(onNext: next)
        case 4: ReadyView(onNext: finish)
        default: EmptyView()
        }
    }

    private func next() {
        withAnimation(.easeInOut(duration: 0.35)) { step += 1 }
    }
    private func finish() {
        withAnimation(.easeInOut(duration: 0.4)) {
            session.onboardingCompleted = true
        }
    }
}
