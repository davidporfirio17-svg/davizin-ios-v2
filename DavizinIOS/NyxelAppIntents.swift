import AppIntents
import UIKit

struct NyxelInjectIntent: AppIntent {
    static var title: LocalizedStringResource = "Inyectar"
    static var description = IntentDescription("Activa la configuración seleccionada en Nyxel External")
    static var openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        await MainActor.run {
            NyxelAutoInjectCoordinator.shared.setPending(.inject)
            NotificationCenter.default.post(name: .nyxelIntentTriggered, object: nil)
        }
        return .result()
    }
}

struct NyxelCleanIntent: AppIntent {
    static var title: LocalizedStringResource = "Limpiar sesión"
    static var description = IntentDescription("Desactiva y limpia la sesión actual")
    static var openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        await MainActor.run {
            NyxelAutoInjectCoordinator.shared.setPending(.clean)
            NotificationCenter.default.post(name: .nyxelIntentTriggered, object: nil)
        }
        return .result()
    }
}

struct NyxelAutoIntent: AppIntent {
    static var title: LocalizedStringResource = "Automático"
    static var description = IntentDescription("Inyecta, abre el juego y limpia automáticamente")
    static var openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        await MainActor.run {
            NyxelAutoInjectCoordinator.shared.setPending(.auto)
            NotificationCenter.default.post(name: .nyxelIntentTriggered, object: nil)
        }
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
    }
}

extension Notification.Name {
    static let nyxelIntentTriggered = Notification.Name("nyxelIntentTriggered")
}
