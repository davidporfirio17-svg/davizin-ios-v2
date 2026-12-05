import SwiftUI
import Combine

// Store compartido de logs. Lo escriben los botones manuales / atajos y lo
// lee la vista Cuenta. Al conectar el motor real, se cambiara append() por
// la cola real del motor; la vista no cambia.

final class NyxelLogStore: ObservableObject {
    static let shared = NyxelLogStore()

    enum Level: String { case info = "INFO", warn = "WARN", error = "ERROR", idle = "IDLE" }

    struct Entry: Identifiable {
        let id = UUID()
        let date: Date
        let level: Level
        let text: String
        var time: String {
            let f = DateFormatter()
            f.dateFormat = "HH:mm"
            return f.string(from: date)
        }
    }

    @Published private(set) var entries: [Entry] = [
        Entry(date: Date(), level: .info, text: "Sesión iniciada · licencia ACTIVA"),
        Entry(date: Date(), level: .info, text: "Dispositivo marcado SUPPORTED"),
        Entry(date: Date(), level: .warn, text: "Motor NX-v2 en modo simulador (sin inyección)")
    ]

    private init() {}

    func append(_ level: Level, _ text: String) {
        let entry = Entry(date: Date(), level: level, text: text)
        DispatchQueue.main.async { [weak self] in
            self?.entries.append(entry)
            // cap a 500
            if let count = self?.entries.count, count > 500 {
                self?.entries.removeFirst(count - 500)
            }
        }
    }

    func clear() {
        DispatchQueue.main.async { [weak self] in
            self?.entries = []
        }
    }
}

// Entorno de juego — elegido por el usuario en el topbar (discreto).
enum NyxelGameEnv: String, CaseIterable, Identifiable {
    case ffMax = "max"
    case ffNormal = "normal"
    var id: String { rawValue }
    var short: String { self == .ffMax ? "FF · MAX" : "FF · NORMAL" }
    var label: String { self == .ffMax ? "Free Fire Max" : "Free Fire" }
    var scheme: String { self == .ffMax ? "freefiremax://" : "freefire://" }
}
