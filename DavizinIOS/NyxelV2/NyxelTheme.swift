import SwiftUI
import Combine

/// Theme vivo: accent color + modo OLED, persistidos y observables.
final class NyxelTheme: ObservableObject {
    static let shared = NyxelTheme()

    enum Accent: String, CaseIterable, Identifiable {
        case cyan, emerald, magenta, amber, violet
        var id: String { rawValue }
        var color: Color {
            switch self {
            case .cyan:    return Color(hex: 0x00D4FF)
            case .emerald: return Color(hex: 0x00FF88)
            case .magenta: return Color(hex: 0xFF4D9B)
            case .amber:   return Color(hex: 0xFFB800)
            case .violet:  return Color(hex: 0xB47CFF)
            }
        }
        var hi: Color {
            switch self {
            case .cyan:    return Color(hex: 0x40E5FF)
            case .emerald: return Color(hex: 0x66FFB3)
            case .magenta: return Color(hex: 0xFF7FB8)
            case .amber:   return Color(hex: 0xFFD35A)
            case .violet:  return Color(hex: 0xD2A8FF)
            }
        }
        var deep: Color {
            switch self {
            case .cyan:    return Color(hex: 0x0088CC)
            case .emerald: return Color(hex: 0x00B35F)
            case .magenta: return Color(hex: 0xB3306A)
            case .amber:   return Color(hex: 0xB37F00)
            case .violet:  return Color(hex: 0x7A4DCC)
            }
        }
        var label: String {
            switch self {
            case .cyan: return "Cian"
            case .emerald: return "Esmeralda"
            case .magenta: return "Rosa"
            case .amber: return "Ámbar"
            case .violet: return "Violeta"
            }
        }
    }

    @Published var accent: Accent
    @Published var oled: Bool

    private let kAccent = "nyxel_v2_accent"
    private let kOLED   = "nyxel_v2_oled"

    private init() {
        let ud = UserDefaults.standard
        accent = Accent(rawValue: ud.string(forKey: kAccent) ?? "") ?? .cyan
        oled   = ud.bool(forKey: kOLED)
    }

    func set(accent: Accent) {
        self.accent = accent
        UserDefaults.standard.set(accent.rawValue, forKey: kAccent)
    }

    func set(oled: Bool) {
        self.oled = oled
        UserDefaults.standard.set(oled, forKey: kOLED)
    }
}
