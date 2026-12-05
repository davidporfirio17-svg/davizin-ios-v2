import AppIntents
import UIKit

// Helper: dispara todo lo del simulador v2 (log + notificacion glass) y,
// si la accion es abrir juego, lanza el scheme.
@MainActor
fileprivate func nyxelPerform(_ action: NyxelAutoAction) {
    NyxelAutoInjectCoordinator.shared.setPending(action)
    switch action {
    case .inject:
        NyxelLogStore.shared.append(.info, "INYECTAR · atajo (simulado)")
        NyxelNotify.activated()
        NyxelInjectCounter.shared.bump()
    case .clean:
        NyxelLogStore.shared.append(.info, "LIMPIAR · atajo (simulado)")
        NyxelNotify.deactivated()
    case .auto:
        NyxelLogStore.shared.append(.info, "AUTO · atajo (simulado)")
        NyxelNotify.activated()
    case .openFF:
        NyxelLogStore.shared.append(.info, "ATAJO · abrir Free Fire")
        if let url = URL(string: "freefire://") { UIApplication.shared.open(url) }
    case .openFFMax:
        NyxelLogStore.shared.append(.info, "ATAJO · abrir Free Fire Max")
        if let url = URL(string: "freefiremax://") { UIApplication.shared.open(url) }
    }
    NotificationCenter.default.post(name: .nyxelIntentTriggered, object: nil)
}

struct NyxelInjectIntent: AppIntent {
    static var title: LocalizedStringResource = "Inyectar"
    static var description = IntentDescription("Activa la configuración seleccionada en Nyxel External")
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        await MainActor.run { nyxelPerform(.inject) }
        return .result()
    }
}

struct NyxelCleanIntent: AppIntent {
    static var title: LocalizedStringResource = "Limpiar sesión"
    static var description = IntentDescription("Desactiva y limpia la sesión actual")
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        await MainActor.run { nyxelPerform(.clean) }
        return .result()
    }
}

struct NyxelAutoIntent: AppIntent {
    static var title: LocalizedStringResource = "Automático"
    static var description = IntentDescription("Inyecta, abre el juego y limpia automáticamente")
    static var openAppWhenRun = false

    func perform() async throws -> some IntentResult {
        await MainActor.run { nyxelPerform(.auto) }
        return .result()
    }
}

struct NyxelOpenFreeFireIntent: AppIntent {
    static var title: LocalizedStringResource = "Abrir Free Fire"
    static var description = IntentDescription("Abre Free Fire directamente desde Nyxel External")
    static var openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        await MainActor.run { nyxelPerform(.openFF) }
        return .result()
    }
}

struct NyxelOpenFreeFireMaxIntent: AppIntent {
    static var title: LocalizedStringResource = "Abrir Free Fire MAX"
    static var description = IntentDescription("Abre Free Fire MAX directamente desde Nyxel External")
    static var openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        await MainActor.run { nyxelPerform(.openFFMax) }
        return .result()
    }
}

@available(iOS 16.4, *)
struct NyxelShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: NyxelInjectIntent(),
            phrases: [
                "Inyectar en \(.applicationName)",
                "Activar \(.applicationName)"
            ],
            shortTitle: "Inyectar",
            systemImageName: "bolt.fill"
        )
        AppShortcut(
            intent: NyxelCleanIntent(),
            phrases: [
                "Limpiar en \(.applicationName)",
                "Desactivar \(.applicationName)"
            ],
            shortTitle: "Limpiar",
            systemImageName: "arrow.uturn.backward"
        )
        AppShortcut(
            intent: NyxelAutoIntent(),
            phrases: [
                "Automático en \(.applicationName)"
            ],
            shortTitle: "Automático",
            systemImageName: "play.fill"
        )
        AppShortcut(
            intent: NyxelOpenFreeFireIntent(),
            phrases: [
                "Abrir Free Fire con \(.applicationName)",
                "Free Fire desde \(.applicationName)"
            ],
            shortTitle: "Abrir Free Fire",
            systemImageName: "flame.fill"
        )
        AppShortcut(
            intent: NyxelOpenFreeFireMaxIntent(),
            phrases: [
                "Abrir Free Fire MAX con \(.applicationName)",
                "Free Fire MAX desde \(.applicationName)"
            ],
            shortTitle: "Abrir Free Fire MAX",
            systemImageName: "flame.circle.fill"
        )
    }
}

extension Notification.Name {
    static let nyxelIntentTriggered = Notification.Name("nyxelIntentTriggered")
}
