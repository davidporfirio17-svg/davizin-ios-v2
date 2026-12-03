import SwiftUI

/// Punto de entrada de Nyxel v2.
/// Flujo estilo Jarvis:
///   1. BootView (3s de animación de sistema cargando)
///   2. LicenseSheet (hoja desde abajo pidiendo key — como Jarvis)
///   3. MainView (AIM / HOLO / OUTFIT / CONFIG con FloatingTabBar)
struct NyxelV2App: View {
    @StateObject private var session = NyxelSession.shared
    @State private var booted = false
    @State private var showLicense = false

    var body: some View {
        ZStack {
            if !booted {
                BootView {
                    withAnimation(.easeInOut(duration: 0.5)) {
                        booted = true
                        if !session.onboardingCompleted {
                            showLicense = true
                        }
                    }
                }
                .transition(.opacity)
            } else {
                MainView()
                    .environmentObject(session)
                    .transition(.opacity)
                    .sheet(isPresented: $showLicense) {
                        LicenseSheet(isPresented: $showLicense)
                            .environmentObject(session)
                            .presentationDetents([.fraction(0.85), .large])
                            .presentationDragIndicator(.hidden)
                            .interactiveDismissDisabled(!session.onboardingCompleted)
                    }
            }
        }
        .preferredColorScheme(.dark)
    }
}
