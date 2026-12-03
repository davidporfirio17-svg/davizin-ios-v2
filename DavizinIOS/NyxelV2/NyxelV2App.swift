import SwiftUI

/// Punto de entrada de Nyxel v2.
/// Es un wrapper SwiftUI que decide: si no hay onboarding completado,
/// muestra OnboardingFlow; si ya, muestra HubView.
///
/// NO es @main todavia — convive con el AppDelegate viejo. Para activar
/// v2 como app principal, hay que cambiar el @main en AppDelegate.
struct NyxelV2App: View {
    @StateObject private var session = NyxelSession.shared

    var body: some View {
        Group {
            if session.onboardingCompleted {
                HubView()
            } else {
                OnboardingFlow()
            }
        }
        .environmentObject(session)
        .preferredColorScheme(.dark)
    }
}
