import UIKit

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

        guard let windowScene = scene as? UIWindowScene else { return }

        let window = UIWindow(windowScene: windowScene)

        // 1. Splash de marca (anillo dibujandose) — se muestra siempre al abrir.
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

    /// 2. Flujo principal real: login -> entorno -> mapa de mision -> operacion.
    /// El aviso real (si el Worker tiene uno publicado en /anuncio) SI se
    /// muestra, pero justo despues de validar la key — eso ya lo hace
    /// DavizinBridge, porque el /check del Worker exige key+hwid: no existe
    /// forma de consultar un aviso antes de que la persona escriba su key.
    private func showMainApp(in window: UIWindow) {
        // Log compatibility status before proceeding
        let compatStatus = NyxelSupportPolicy.status.label
        nyxelLog("Scene loading: Compatibility status = \(compatStatus)", level: "INFO")
        
        let rootViewController = ViewController()
        rootViewController.modalPresentationStyle = .fullScreen

        let bridge = DavizinBridge()
        bridge.connect(to: rootViewController)
        self.bridge = bridge

        UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve) {
            window.rootViewController = rootViewController
        }

        donateShortcutActivities()
    }

    private func donateShortcutActivities() {
        let items: [(String, String)] = [
            ("nyxelext.shortcut.inject", "Inyectar"),
            ("nyxelext.shortcut.clean", "Limpiar sesión"),
            ("nyxelext.shortcut.auto", "Automático"),
        ]
        for (type, title) in items {
            let activity = NSUserActivity(activityType: type)
            activity.title = title
            activity.suggestedInvocationPhrase = title
            activity.isEligibleForSearch = true
            activity.isEligibleForPrediction = true
            activity.persistentIdentifier = type
            activity.becomeCurrent()
        }
    }

    func scene(_ scene: UIScene, continue userActivity: NSUserActivity) {
        let actionMap: [String: NyxelAutoAction] = [
            "nyxelext.shortcut.inject": .inject,
            "nyxelext.shortcut.clean": .clean,
            "nyxelext.shortcut.auto": .auto
        ]
        guard let action = actionMap[userActivity.activityType] else { return }
        NyxelAutoInjectCoordinator.shared.setPending(action)
        NyxelActivityLog.record("Siri shortcut: \(userActivity.activityType)")

        if let bridge, let vc = window?.rootViewController as? ViewController,
           !bridge.currentKey.isEmpty {
            vc.showOperationScreen()
            NyxelAutoInjectCoordinator.shared.executeAfterLogin(bridge: bridge, viewController: vc)
        }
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
