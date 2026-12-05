import UIKit
import UserNotifications

// NyxelNotify — banner "glass" cuando el usuario activa/limpia desde los
// atajos estando dentro del juego. Reusa el banner nativo de iOS, que ya
// es glass en iOS 16+.

enum NyxelNotify {
    static func activated() {
        fire(title: "Opción activada", body: "Nyxel aplicó el holograma en \(envLabel()).")
    }

    static func deactivated() {
        fire(title: "Opción desactivada", body: "Asset restaurado. Puedes seguir jugando limpio.")
    }

    static func preFireOpened() {
        fire(title: "Abriendo \(envLabel())", body: "Pre-fire lanzado. Carga la partida.")
    }

    private static func envLabel() -> String {
        let raw = UserDefaults.standard.string(forKey: "nyxel_v2_game_env") ?? NyxelGameEnv.ffMax.rawValue
        return (NyxelGameEnv(rawValue: raw) ?? .ffMax).label
    }

    private static func fire(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        content.threadIdentifier = "nyxel.v2.action"
        let request = UNNotificationRequest(
            identifier: "nyxel.v2." + UUID().uuidString,
            content: content,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 0.1, repeats: false)
        )
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}
