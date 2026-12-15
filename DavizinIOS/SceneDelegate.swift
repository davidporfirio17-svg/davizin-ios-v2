import UIKit
import SwiftUI

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    private var bridge: DavizinBridge?

    private var useNyxelV2: Bool {
        UserDefaults.standard.bool(forKey: "nyxel_use_v2_ui")
    }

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

        let splash = SplashViewController()
        splash.modalPresentationStyle = .fullScreen
        splash.onFinished = { [weak self] in
            self?.showMainApp(in: window)
        }

        window.rootViewController = splash
        self.window = window
        window.makeKeyAndVisible()
    }

    private func showMainApp(in window: UIWindow) {
        let compatStatus = NyxelSupportPolicy.status.label
        nyxelLog("Scene loading: Compatibility status = \(compatStatus)", level: "INFO")

        if useNyxelV2 {
            showNyxelV2(in: window)
        } else {
            showClassicUI(in: window)
        }
    }

    private func showNyxelV2(in window: UIWindow) {
        nyxelLog("Scene: loading NyxelV2 UI (SwiftUI)", level: "INFO")
        let nyxelV2 = UIHostingController(rootView: NyxelApp())
        nyxelV2.modalPresentationStyle = .fullScreen

        UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve) {
            window.rootViewController = nyxelV2
        }
    }

    private func showClassicUI(in window: UIWindow) {
        let rootViewController = ViewController()
        rootViewController.modalPresentationStyle = .fullScreen

        let bridge = DavizinBridge()
        bridge.connect(to: rootViewController)
        self.bridge = bridge

        UIView.transition(with: window, duration: 0.3, options: .transitionCrossDissolve) {
            window.rootViewController = rootViewController
        }
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        guard let url = URLContexts.first?.url,
              url.scheme == "nyxelext",
              let action = NyxelAutoAction(rawValue: url.host ?? "") else { return }
        NyxelAutoInjectCoordinator.shared.setPending(action)
        NyxelActivityLog.record("URL scheme recibido: \(url.absoluteString)")

        if useNyxelV2 {
            // Flujo rapido por atajo: sin preflight ni confirmacion de entorno.
            // Se dispara DIRECTO sobre el bridge y la UI solo muestra el estado
            // final (succeeded/failed) via operationState.
            let v2bridge = NyxelV2Bridge.shared
            if v2bridge.isLoggedIn {
                switch action {
                case .inject, .auto:
                    v2bridge.inject { ok, _ in
                        if ok { SoundService.shared.playActivationVoice() }
                    }
                case .clean:
                    v2bridge.clean { ok, _ in
                        if ok { SoundService.shared.playDeactivationVoice() }
                    }
                }
            }
        } else if let bridge, let vc = window?.rootViewController as? ViewController,
           !bridge.currentKey.isEmpty {
            vc.showOperationScreen()
            NyxelAutoInjectCoordinator.shared.executeAfterLogin(bridge: bridge, viewController: vc)
        }
    }

    func sceneWillResignActive(_ scene: UIScene) {}
    func sceneDidBecomeActive(_ scene: UIScene) {}
}
