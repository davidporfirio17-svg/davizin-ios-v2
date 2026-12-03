import SwiftUI

/// Punto de entrada de Nyxel v2.
/// Flujo estilo Jarvis Access Control:
///   1. BootView (3s de sistema cargando)
///   2. OnboardingView full-screen con 3 pasos: LICENCIA → UDID → UID FF
///   3. MainView (AIM / HOLO / OUTFIT / CONFIG con FloatingTabBar)
struct NyxelV2App: View {
    @StateObject private var session = NyxelSession.shared
    @State private var booted = false
    @State private var showOnboarding = true

    var body: some View {
        ZStack {
            if !booted {
                BootView {
                    withAnimation(.easeInOut(duration: 0.5)) {
                        booted = true
                        showOnboarding = !session.onboardingCompleted
                    }
                }
                .transition(.opacity)
            } else if showOnboarding && !session.onboardingCompleted {
                LicenseSheet(isPresented: $showOnboarding)
                    .environmentObject(session)
                    .transition(.opacity)
            } else {
                MainView()
                    .environmentObject(session)
                    .transition(.opacity)
            }
        }
        .preferredColorScheme(.dark)
    }
}
