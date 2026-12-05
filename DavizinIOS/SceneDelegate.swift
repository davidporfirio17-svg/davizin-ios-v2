import UIKit
import SwiftUI

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        if let url = connectionOptions.urlContexts.first?.url,
           url.scheme == "nyxelext",
           let action = NyxelAutoAction(rawValue: url.host ?? "") {
            NyxelAutoInjectCoordinator.shared.setPending(action)
        }

        if let shortcut = connectionOptions.shortcutItem {
            handleQuickAction(shortcut)
        }

        guard let windowScene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: windowScene)

        // Nyxel v2 UI: puro SwiftUI. El árbol UIKit viejo ya no existe.
        let rootViewController = UIHostingController(rootView: NyxelApp())
        rootViewController.view.backgroundColor = UIColor(red: 0x0B/255, green: 0x0F/255, blue: 0x1A/255, alpha: 1)

        window.rootViewController = rootViewController
        self.window = window
        window.makeKeyAndVisible()
    }

    func windowScene(_ windowScene: UIWindowScene, performActionFor shortcutItem: UIApplicationShortcutItem, completionHandler: @escaping (Bool) -> Void) {
        completionHandler(handleQuickAction(shortcutItem))
    }

    @discardableResult
    private func handleQuickAction(_ shortcutItem: UIApplicationShortcutItem) -> Bool {
        let actionMap: [String: NyxelAutoAction] = [
            "nyxelext.quick.inject": .inject,
            "nyxelext.quick.clean": .clean,
            "nyxelext.quick.auto": .auto
        ]
        guard let action = actionMap[shortcutItem.type] else { return false }
        NyxelAutoInjectCoordinator.shared.setPending(action)
        dispatchSimulated(action)
        return true
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let url = URLContexts.first?.url,
              url.scheme == "nyxelext",
              let action = NyxelAutoAction(rawValue: url.host ?? "") else { return }
        NyxelAutoInjectCoordinator.shared.setPending(action)
        dispatchSimulated(action)
    }

    private func dispatchSimulated(_ action: NyxelAutoAction) {
        switch action {
        case .inject:
            NyxelLogStore.shared.append(.info, "INYECTAR · URL atajo (simulado)")
            NyxelNotify.activated()
            NyxelInjectCounter.shared.bump()
        case .clean:
            NyxelLogStore.shared.append(.info, "LIMPIAR · URL atajo (simulado)")
            NyxelNotify.deactivated()
        case .auto:
            NyxelLogStore.shared.append(.info, "AUTO · URL atajo (simulado)")
            NyxelNotify.activated()
        case .openFF:
            NyxelLogStore.shared.append(.info, "URL atajo · abrir Free Fire")
            if let url = URL(string: "freefire://") { UIApplication.shared.open(url) }
        case .openFFMax:
            NyxelLogStore.shared.append(.info, "URL atajo · abrir Free Fire Max")
            if let url = URL(string: "freefiremax://") { UIApplication.shared.open(url) }
        }
    }

    func sceneWillResignActive(_ scene: UIScene) {}
    func sceneDidBecomeActive(_ scene: UIScene) {}
}
