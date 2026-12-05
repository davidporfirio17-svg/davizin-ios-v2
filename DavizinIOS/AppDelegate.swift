import UIKit
import UserNotifications
#if canImport(Darwin)
import Darwin
#endif

// Anti-debugger: PT_DENY_ATTACH impide que lldb/Frida se adjunten al proceso en Release.
// Si ya hay un debugger adjunto, la llamada mata el proceso. En Debug lo saltamos para
// seguir usando Xcode. ptrace no está declarado en el header público, así que se enlaza
// por símbolo con dlsym — práctica estándar para esto en iOS.
@inline(__always) private func nx_deny_attach() {
    #if !DEBUG
    typealias PtraceT = @convention(c) (CInt, pid_t, CInt, CInt) -> CInt
    guard let handle = dlopen(nil, RTLD_NOW),
          let sym = dlsym(handle, "ptrace") else { return }
    let f = unsafeBitCast(sym, to: PtraceT.self)
    _ = f(31 /* PT_DENY_ATTACH */, 0, 0, 0)
    #endif
}

@main
final class AppDelegate: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        nx_deny_attach()
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
        // Borra TODAS las notificaciones viejas (pendientes y ya entregadas)
        // para que no sigan apareciendo los avisos del motor antiguo.
        UNUserNotificationCenter.current().removeAllPendingNotificationRequests()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        UIApplication.shared.applicationIconBadgeNumber = 0
        return true
    }

    private func clearLegacyInjectionNotifications() {
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { requests in
            let identifiers = requests
                .filter { Self.isLegacyInjectionNotification($0.content) }
                .map(\.identifier)
            center.removePendingNotificationRequests(withIdentifiers: identifiers)
        }
        center.getDeliveredNotifications { notifications in
            let identifiers = notifications
                .filter { Self.isLegacyInjectionNotification($0.request.content) }
                .map { $0.request.identifier }
            center.removeDeliveredNotifications(withIdentifiers: identifiers)
        }
    }

    private static func isLegacyInjectionNotification(_ content: UNNotificationContent) -> Bool {
        let title = content.title.uppercased()
        return ["PASO", "SUCCESS", "FATAL", "NSERROR", "EXCEPTION"].contains { title.contains($0) }
    }

    /// Mostrar el recordatorio aunque Nyxel todavía esté en primer plano.
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }
}
