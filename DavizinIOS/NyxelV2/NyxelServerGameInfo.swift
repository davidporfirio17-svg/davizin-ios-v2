import Foundation

/// Solo informativo: guarda la versión del juego que el servidor detecta
/// automáticamente del App Store cada día. No bloquea nada — si no funciona,
/// el admin activa el Mantenimiento desde el panel.
enum NyxelServerGameInfo {
    private static let kFF  = "nyxel.server.latestFF"
    private static let kMax = "nyxel.server.latestFFMax"
    private static let kAt  = "nyxel.server.latestCheckedAt"

    static func save(_ g: KeyGameInfo) {
        let ud = UserDefaults.standard
        ud.set(g.latest_ff ?? "", forKey: kFF)
        ud.set(g.latest_ffmax ?? "", forKey: kMax)
        if let at = g.latest_checked_at { ud.set(at, forKey: kAt) }
    }

    static func latestVersion(for game: DavizinGame) -> String {
        UserDefaults.standard.string(forKey: game == .freeFireMax ? kMax : kFF) ?? ""
    }

    static var lastCheckedAt: Int64 {
        Int64(UserDefaults.standard.integer(forKey: kAt))
    }
}
