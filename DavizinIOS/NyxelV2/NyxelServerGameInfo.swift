import Foundation

enum NyxelServerGameInfo {
    private static let kFF  = "nyxel.server.supportedFF"
    private static let kMax = "nyxel.server.supportedFFMax"
    private static let kBlock = "nyxel.server.blockOnMismatch"

    static func save(_ g: KeyGameInfo) {
        let ud = UserDefaults.standard
        ud.set(g.supported_ff ?? "", forKey: kFF)
        ud.set(g.supported_ffmax ?? "", forKey: kMax)
        ud.set(g.block_on_mismatch ?? false, forKey: kBlock)
    }

    static func supportedVersion(for game: DavizinGame) -> String {
        UserDefaults.standard.string(forKey: game == .freeFireMax ? kMax : kFF) ?? ""
    }

    static var blockOnMismatch: Bool {
        UserDefaults.standard.bool(forKey: kBlock)
    }

    /// Resultado de compararla con la del App Store.
    enum MismatchState {
        case noServerData
        case noStoreData
        case match
        case mismatch(storeVersion: String, supportedVersion: String)
    }

    static func mismatchState(for game: DavizinGame) -> MismatchState {
        let supported = supportedVersion(for: game).trimmingCharacters(in: .whitespaces)
        guard !supported.isEmpty else { return .noServerData }
        guard let store = NyxelGameVersionChecker.shared.savedVersion(for: game), !store.isEmpty else {
            return .noStoreData
        }
        return store == supported ? .match : .mismatch(storeVersion: store, supportedVersion: supported)
    }
}
