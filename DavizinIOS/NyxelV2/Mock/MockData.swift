import Foundation
import SwiftUI

/// Datos fake para el UI de adorno. Cuando enganchemos el Worker nuevo,
/// solo reemplazamos este archivo por el fetcher real.
enum MockData {

    struct Mode: Identifiable {
        let id: String
        let name: String
        let category: Category
        let icon: String
        let tier: NyxelSession.Tier
        let description: String

        enum Category: String, CaseIterable {
            case zone     = "Zona"
            case antenna  = "Antena"
            case hologram = "Holograma"
            case special  = "Especial"

            var color: Color {
                switch self {
                case .zone:     return NyxelPalette.accent
                case .antenna:  return NyxelPalette.success
                case .hologram: return NyxelPalette.warning
                case .special:  return NyxelPalette.danger
                }
            }

            var icon: String {
                switch self {
                case .zone:     return "scope"
                case .antenna:  return "antenna.radiowaves.left.and.right"
                case .hologram: return "sparkles"
                case .special:  return "bolt.fill"
                }
            }
        }
    }

    static let modes: [Mode] = [
        Mode(id: "pecho",         name: "Pecho",         category: .zone,     icon: "figure.stand",             tier: .basic, description: "Zona pecho — modo clásico"),
        Mode(id: "cuello",        name: "Cuello",        category: .zone,     icon: "figure.walk",              tier: .basic, description: "Zona cuello estable"),
        Mode(id: "head",          name: "Head",          category: .zone,     icon: "person.circle",            tier: .pro,   description: "Zona cabeza — precisión máxima"),
        Mode(id: "drag",          name: "Drag",          category: .zone,     icon: "arrow.up.and.down",        tier: .basic, description: "Arrastre mejorado"),
        Mode(id: "pecho-antena",  name: "Pecho + Antena",category: .antenna,  icon: "figure.stand",             tier: .pro,   description: "Combo pecho con antena"),
        Mode(id: "cuello-antena", name: "Cuello + Antena",category: .antenna, icon: "figure.walk",              tier: .pro,   description: "Combo cuello con antena"),
        Mode(id: "head-antena",   name: "Head + Antena", category: .antenna,  icon: "person.circle",            tier: .owner, description: "Combo head premium"),
        Mode(id: "holo-rgb",      name: "RGB",           category: .hologram, icon: "sparkles",                 tier: .pro,   description: "Shader RGB completo"),
        Mode(id: "holo-wz",       name: "Warzone",       category: .hologram, icon: "sparkles.rectangle.stack", tier: .owner, description: "Shader estilo Warzone"),
        Mode(id: "holo-jay",      name: "Jay",           category: .hologram, icon: "sparkle",                  tier: .reseller, description: "Shader Jay"),
    ]

    struct ActivityLog: Identifiable {
        let id = UUID()
        let timestamp: Date
        let type: LogType
        let message: String

        enum LogType {
            case info, success, warning, error
            var color: Color {
                switch self {
                case .info:    return NyxelPalette.accent
                case .success: return NyxelPalette.success
                case .warning: return NyxelPalette.warning
                case .error:   return NyxelPalette.danger
                }
            }
            var icon: String {
                switch self {
                case .info:    return "info.circle.fill"
                case .success: return "checkmark.circle.fill"
                case .warning: return "exclamationmark.triangle.fill"
                case .error:   return "xmark.circle.fill"
                }
            }
        }
    }

    static let recentActivity: [ActivityLog] = [
        ActivityLog(timestamp: Date().addingTimeInterval(-60),    type: .success, message: "Modo Pecho activado"),
        ActivityLog(timestamp: Date().addingTimeInterval(-180),   type: .info,    message: "Container de FF detectado"),
        ActivityLog(timestamp: Date().addingTimeInterval(-300),   type: .success, message: "Limpieza completada"),
        ActivityLog(timestamp: Date().addingTimeInterval(-3600),  type: .info,    message: "Sesión iniciada"),
    ]
}
