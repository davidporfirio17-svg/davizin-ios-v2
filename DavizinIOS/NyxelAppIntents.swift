import Foundation
import AppIntents
import UIKit

// AppIntents permiten que Atajos ejecute acciones sin traer Nyxel al frente.
// En el atajo se buscan por nombre: "Inyectar NYXEL" y "Limpiar NYXEL".

@available(iOS 16.0, *)
struct NyxelInjectIntent: AppIntent {
    static let title: LocalizedStringResource = "Inyectar NYXEL"
    static let description = IntentDescription(
        "Inyecta el modo activo sin salir del juego."
    )
    static var openAppWhenRun: Bool = false
    static var isDiscoverable: Bool = true

    func perform() async throws -> some IntentResult {
        let bridge = NyxelV2Bridge.shared
        guard bridge.isLoggedIn else {
            throw NyxelIntentError.notLoggedIn
        }
        let ok: Bool = await withCheckedContinuation { cont in
            bridge.inject { success, _ in cont.resume(returning: success) }
        }
        if ok {
            SoundService.shared.playActivationVoice()
            // Esperar a que el audio termine; si retornamos antes,
            // iOS puede matar el proceso del intent a medio sonido.
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            NyxelActivityLog.record("Atajo (AppIntent): inyección OK")
        } else {
            NyxelActivityLog.record("Atajo (AppIntent): inyección FALLO")
        }
        return .result()
    }
}

@available(iOS 16.0, *)
struct NyxelCleanIntent: AppIntent {
    static let title: LocalizedStringResource = "Limpiar NYXEL"
    static let description = IntentDescription(
        "Limpia la inyección activa sin salir del juego."
    )
    static var openAppWhenRun: Bool = false
    static var isDiscoverable: Bool = true

    func perform() async throws -> some IntentResult {
        let bridge = NyxelV2Bridge.shared
        guard bridge.isLoggedIn else {
            throw NyxelIntentError.notLoggedIn
        }
        let ok: Bool = await withCheckedContinuation { cont in
            bridge.clean { success, _ in cont.resume(returning: success) }
        }
        if ok {
            SoundService.shared.playDeactivationVoice()
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            NyxelActivityLog.record("Atajo (AppIntent): limpieza OK")
        } else {
            NyxelActivityLog.record("Atajo (AppIntent): limpieza FALLO")
        }
        return .result()
    }
}

@available(iOS 16.0, *)
enum NyxelIntentError: Error, CustomLocalizedStringResourceConvertible {
    case notLoggedIn
    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .notLoggedIn: return "Inicia sesión en NYXEL primero."
        }
    }
}

@available(iOS 16.0, *)
struct NyxelShortcutsProvider: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: NyxelInjectIntent(),
            phrases: [
                "Inyecta con \(.applicationName)",
                "Inyectar modo en \(.applicationName)"
            ],
            shortTitle: "Inyectar NYXEL",
            systemImageName: "bolt.fill"
        )
        AppShortcut(
            intent: NyxelCleanIntent(),
            phrases: [
                "Limpia con \(.applicationName)",
                "Limpiar inyección en \(.applicationName)"
            ],
            shortTitle: "Limpiar NYXEL",
            systemImageName: "trash.fill"
        )
    }
}
