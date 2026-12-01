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

@_silgen_name("ALGetGrappaToken")
private func retainGrappaTokenSymbol(
    _ version: UInt32,
    _ deviceType: UInt32,
    _ protocolVersion: UInt32,
    _ output: UnsafeMutablePointer<UInt8>?,
    _ maximumLength: Int,
    _ outputLength: UnsafeMutablePointer<Int>?,
    _ errorBuffer: UnsafeMutablePointer<CChar>?,
    _ errorLength: Int
) -> Int32

@main
final class AppDelegate: UIResponder, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        nx_deny_attach()
        NyxelRuntimeGuard.runChecks()
        // Initialize Nyxel logging and system detection
        _ = retainGrappaTokenSymbol(0, 0, 0, nil, 0, nil, nil, 0)
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            NyxelActivityLog.record("Notificaciones: permiso=\(granted ? "sí" : "no")\(error.map { " error: \($0)" } ?? "")")
        }
        clearLegacyInjectionNotifications()
        application.logNyxelLaunchInfo()
        // Precarga el catálogo de items (ropa/banners/pets/...) en background
        // para que la primera búsqueda de UID resuelva URLs al instante.
        NyxelItemCatalog.shared.preload()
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
