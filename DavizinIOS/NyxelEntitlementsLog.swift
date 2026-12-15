import Foundation
import UIKit

// Al arrancar, loguea los entitlements reales del binario firmado.
// Ayuda a diagnosticar si el signer (Esign, AltStore, CI) conservó
// com.apple.developer.siri necesario para blobswap/hotd0g en iOS 27.3+.
enum NyxelEntitlementsLog {
    static func dumpOnce() {
        DispatchQueue.global(qos: .utility).async {
            let keysOfInterest = [
                "com.apple.developer.siri",
                "com.apple.developer.networking.networkextension",
                "com.apple.developer.networking.vpn.api",
                "com.apple.developer.kernel.extended-virtual-addressing",
                "com.apple.developer.kernel.increased-memory-limit",
                "get-task-allow",
                "application-identifier",
                "com.apple.developer.team-identifier",
            ]
            guard let path = Bundle.main.executablePath,
                  let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else {
                NyxelLogStore.shared.append(.warn, "Entitlements: no se pudo abrir el ejecutable")
                return
            }
            // Buscar bloques <plist> embebidos en __TEXT.__entitlements del Mach-O.
            // Es más simple: escaneamos por el marker "<plist" y leemos hasta "</plist>".
            let marker = Data("<?xml".utf8)
            var searchFrom = 0
            var found: String? = nil
            while searchFrom < data.count - marker.count {
                let range = NSRange(location: searchFrom, length: data.count - searchFrom)
                guard let start = data.range(of: marker, options: [], in: searchFrom..<data.count) else { break }
                let endMarker = Data("</plist>".utf8)
                if let end = data.range(of: endMarker, options: [], in: start.lowerBound..<data.count) {
                    let chunk = data.subdata(in: start.lowerBound..<end.upperBound)
                    if let s = String(data: chunk, encoding: .utf8), s.contains("application-identifier") {
                        found = s
                        break
                    }
                    searchFrom = end.upperBound
                } else {
                    break
                }
                _ = range
            }
            guard let plistString = found else {
                NyxelLogStore.shared.append(.warn, "Entitlements: no encontrados en el binario")
                return
            }
            for k in keysOfInterest {
                let has = plistString.contains("<key>\(k)</key>")
                let marker = has ? "✅" : "❌"
                NyxelLogStore.shared.append(.info, "Entitlement \(marker) \(k)")
            }
        }
    }
}
