import SwiftUI

/// Punto de entrada de Nyxel v2.
/// AppBackground vivo (gradientes animados + starfield + scanline + ember)
/// detrás de TODA la app — exactamente el patrón que Jarvis usa con su
/// `AppBackground` + `LoopingVideoBackground`.
struct NyxelV2App: View {
    @StateObject private var session = NyxelSession.shared
    @State private var booted = false
    @State private var showOnboarding = true

    var body: some View {
        ZStack {
            AppBackground()  // << fondo global vivo para todas las pantallas

            Group {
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
        }
        .preferredColorScheme(.dark)
    }
}
