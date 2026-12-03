import Foundation
import SwiftUI
import UIKit

/// Estado global de la sesión. Como ahora es puro UI de adorno, los datos
/// son mockeados. Cuando enganchemos el Worker nuevo, solo cambia la fuente.
final class NyxelSession: ObservableObject {
    static let shared = NyxelSession()

    @Published var onboardingCompleted: Bool = false
    @Published var licenseKey: String = ""
    @Published var tier: Tier = .basic
    @Published var remainingSeconds: Int = 2_592_000 // 30 días mock
    @Published var udid: String = ""
    @Published var deviceModel: String = ""
    @Published var iosVersion: String = ""

    enum Tier: String {
        case basic, pro, reseller, owner

        var displayName: String {
            switch self {
            case .basic:    return "Basic"
            case .pro:      return "Pro"
            case .reseller: return "Reseller"
            case .owner:    return "Owner"
            }
        }

        var color: Color {
            switch self {
            case .basic:    return NyxelPalette.textSecondary
            case .pro:      return NyxelPalette.accent
            case .reseller: return NyxelPalette.warning
            case .owner:    return NyxelPalette.success
            }
        }
    }

    private init() {
        // Capturar info real del dispositivo (no requiere Apple Dev)
        self.udid = UIDevice.current.identifierForVendor?.uuidString ?? "N/A"
        self.deviceModel = NyxelSession.hardwareModel()
        self.iosVersion = UIDevice.current.systemVersion
    }

    private static func hardwareModel() -> String {
        var sysinfo = utsname()
        uname(&sysinfo)
        let machine = withUnsafePointer(to: &sysinfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
        return mapMachineToName(machine)
    }

    private static func mapMachineToName(_ machine: String) -> String {
        let map: [String: String] = [
            "iPhone14,7": "iPhone 14", "iPhone14,8": "iPhone 14 Plus",
            "iPhone15,2": "iPhone 14 Pro", "iPhone15,3": "iPhone 14 Pro Max",
            "iPhone15,4": "iPhone 15", "iPhone15,5": "iPhone 15 Plus",
            "iPhone16,1": "iPhone 15 Pro", "iPhone16,2": "iPhone 15 Pro Max",
            "iPhone17,1": "iPhone 16 Pro", "iPhone17,2": "iPhone 16 Pro Max",
            "iPhone17,3": "iPhone 16", "iPhone17,4": "iPhone 16 Plus",
        ]
        return map[machine] ?? machine
    }
}
