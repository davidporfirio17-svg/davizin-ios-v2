import UIKit
import SwiftUI

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var bridge: DavizinBridge?

    func scene(
        _ scene: UIScene,
        willConnectTo session: UISceneSession,
        options connectionOptions: UIScene.ConnectionOptions
    ) {
        if let url = connectionOptions.urlContexts.first?.url,
           url.scheme == "nyxelext",
           let action = NyxelAutoAction(rawValue: url.host ?? "") {
            NyxelAutoInjectCoordinator.shared.setPending(action)
            NyxelActivityLog.record("URL scheme en launch: \(url.absoluteString)")
        }

        if let shortcut = connectionOptions.shortcutItem {
            handleQuickAction(shortcut)
        }

        guard let windowScene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: windowScene)

        let splash = SplashViewController()
        splash.modalPresentationStyle = .fullScreen
        splash.onFinished = { [weak self] in
            self?.showMainApp(in: window)
        }

        window.rootViewController = splash
        self.window = window
        window.makeKeyAndVisible()

        NotificationCenter.default.addObserver(self, selector: #selector(handleIntentTriggered), name: .nyxelIntentTriggered, object: nil)
    }

    @objc private func handleIntentTriggered() {
        guard let bridge, let vc = window?.rootViewController as? ViewController,
              !bridge.currentKey.isEmpty else { return }
        vc.showOperationScreen()
        NyxelAutoInjectCoordinator.shared.executeAfterLogin(bridge: bridge, viewController: vc)
    }

    private func showMainApp(in window: UIWindow) {
        let compatStatus = NyxelSupportPolicy.status.label
        nyxelLog("Scene loading: Compatibility status = \(compatStatus)", level: "INFO")

        // Nyxel v2 UI: puro SwiftUI. UIKit (ViewController) queda archivado
        // por si queremos volver temporalmente, pero el entry oficial es v2.
        let rootViewController = UIHostingController(rootView: NyxelV2App())
        rootViewController.modalPresentationStyle = .fullScreen
        rootViewController.view.backgroundColor = UIColor(red: 0x0B/255, green: 0x0F/255, blue: 0x1A/255, alpha: 1)

        UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve) {
            window.rootViewController = rootViewController
        }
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
        NyxelActivityLog.record("Quick Action: \(shortcutItem.type)")

        if let bridge, let vc = window?.rootViewController as? ViewController,
           !bridge.currentKey.isEmpty {
            vc.showOperationScreen()
            NyxelAutoInjectCoordinator.shared.executeAfterLogin(bridge: bridge, viewController: vc)
        }
        return true
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let url = URLContexts.first?.url,
              url.scheme == "nyxelext",
              let action = NyxelAutoAction(rawValue: url.host ?? "") else { return }
        NyxelAutoInjectCoordinator.shared.setPending(action)
        NyxelActivityLog.record("URL scheme recibido: \(url.absoluteString)")

        if let bridge, let vc = window?.rootViewController as? ViewController,
           !bridge.currentKey.isEmpty {
            vc.showOperationScreen()
            NyxelAutoInjectCoordinator.shared.executeAfterLogin(bridge: bridge, viewController: vc)
        }
    }

    func sceneWillResignActive(_ scene: UIScene) {}

    func sceneDidBecomeActive(_ scene: UIScene) {
        window?.overrideUserInterfaceStyle = NyxelAppearanceStore.uiStyle
    }
}
