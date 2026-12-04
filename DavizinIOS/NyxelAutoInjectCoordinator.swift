import Foundation

enum NyxelAutoAction: String {
    case inject
    case clean
    case auto
    case openFF = "open-ff"
    case openFFMax = "open-ffmax"
}

final class NyxelAutoInjectCoordinator {
    static let shared = NyxelAutoInjectCoordinator()
    private init() {}

    private(set) var pendingAction: NyxelAutoAction?

    func setPending(_ action: NyxelAutoAction) { pendingAction = action }
    func consumePending() -> NyxelAutoAction? {
        let a = pendingAction; pendingAction = nil; return a
    }
    func hasPending() -> Bool { pendingAction != nil }
}
