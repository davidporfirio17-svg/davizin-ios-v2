import Foundation
import UIKit

/// Deteccion pasiva de entorno hostil. NO bloquea al usuario — un cliente
/// legitimo con JB sigue funcionando. Solo marca `isSuspicious` y lo loguea
/// una vez por sesion, para que el panel (futuro) pueda ver patrones.
///
/// Que detecta:
///  - Rutas y dylibs clasicas de jailbreak (Cydia, Sileo, substrate, ...)
///  - Carga de MobileSubstrate / FridaGadget / cycript (indicadores de hooking)
///  - Capacidad de escribir fuera del sandbox (toque abajo de /var/tmp)
///
/// No detecta Frida USB attach puro sobre un proceso sano — para eso haria
/// falta un check periodico de integridad de simbolos en runtime, y costaria
/// mas de lo que pide este audit.
enum NyxelRuntimeGuard {
    private(set) static var isJailbroken: Bool = false
    private(set) static var hookingSuspected: Bool = false
    private static var didRun: Bool = false

    static var isSuspicious: Bool { isJailbroken || hookingSuspected }

    /// Correrlo una vez al arranque. Idempotente.
    static func runChecks() {
        if didRun { return }
        didRun = true

        isJailbroken = detectJailbreak()
        hookingSuspected = detectHooking()

        if isJailbroken {
            NyxelActivityLog.record("RuntimeGuard: JB detectado")
        }
        if hookingSuspected {
            NyxelActivityLog.record("RuntimeGuard: posible instrumentacion dinamica")
        }
    }

    private static func detectJailbreak() -> Bool {
        let paths = [
            "/Applications/Cydia.app",
            "/Applications/Sileo.app",
            "/Applications/Zebra.app",
            "/private/var/lib/apt/",
            "/private/var/lib/cydia",
            "/private/etc/apt",
            "/private/var/stash",
            "/usr/bin/ssh",
            "/usr/sbin/sshd",
            "/usr/libexec/ssh-keysign",
            "/Library/MobileSubstrate/MobileSubstrate.dylib",
            "/Library/MobileSubstrate/DynamicLibraries",
            "/usr/lib/libjailbreak.dylib",
            "/usr/lib/libhooker.dylib",
            "/var/jb"
        ]
        for p in paths {
            if FileManager.default.fileExists(atPath: p) { return true }
        }

        // Prueba de escritura fuera del sandbox. En iOS normal, esto falla
        // porque el proceso solo puede escribir en su propio Container.
        let probe = "/private/jb_probe_" + UUID().uuidString.prefix(8)
        do {
            try "x".write(toFile: String(probe), atomically: false, encoding: .utf8)
            try? FileManager.default.removeItem(atPath: String(probe))
            return true
        } catch {
            return false
        }
    }

    private static func detectHooking() -> Bool {
        // Busca dylibs cargados que delaten Frida / cycript / substrate / libhooker.
        let suspects = [
            "FridaGadget", "frida-agent", "cynject", "cycript",
            "SubstrateLoader", "MobileSubstrate", "libhooker",
            "ElleKit", "Substitute"
        ]
        let count = Int(_dyld_image_count())
        for i in 0..<count {
            guard let nameC = _dyld_get_image_name(UInt32(i)) else { continue }
            let name = String(cString: nameC).lowercased()
            for s in suspects {
                if name.contains(s.lowercased()) { return true }
            }
        }
        return false
    }
}
