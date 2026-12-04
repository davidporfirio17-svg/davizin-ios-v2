import UIKit
import UserNotifications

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
    private var isRunning = false
    private var runningStartedAt: Date?

    func setPending(_ action: NyxelAutoAction) {
        pendingAction = action
    }

    func consumePending() -> NyxelAutoAction? {
        let action = pendingAction
        pendingAction = nil
        return action
    }

    func hasPending() -> Bool {
        pendingAction != nil
    }

    func executeAfterLogin(bridge: DavizinBridge, viewController: ViewController) {
        guard let action = consumePending() else { return }

        if isRunning, let started = runningStartedAt, Date().timeIntervalSince(started) > 180 {
            NyxelActivityLog.record("Auto: isRunning trabado por \(Int(Date().timeIntervalSince(started)))s, reseteando")
            isRunning = false
        }

        guard !isRunning else { return }
        isRunning = true
        runningStartedAt = Date()

        switch action {
        case .inject:
            runAutoInject(bridge: bridge, viewController: viewController)
        case .clean:
            runAutoClean(bridge: bridge, viewController: viewController)
        case .auto:
            runAutoFull(bridge: bridge, viewController: viewController)
        case .openFF:
            runOpenGame(.freeFire, viewController: viewController)
        case .openFFMax:
            runOpenGame(.freeFireMax, viewController: viewController)
        }
    }

    // MARK: - Open game (shortcut-only, sin inyección)

    private func runOpenGame(_ game: DavizinGame, viewController: ViewController) {
        NyxelActivityLog.record("Shortcut: abrir juego directamente — \(game.rawValue)")
        viewController.setOperationProgress("Abriendo \(game.rawValue)...")
        DispatchQueue.main.async { [weak self] in
            Self.openGame(game, from: viewController)
            self?.isRunning = false
        }
    }

    // MARK: - Auto Full (inject → open game → clean in background)

    private func runAutoFull(bridge: DavizinBridge, viewController: ViewController) {
        let game = savedGame()
        let mode = savedMode()

        guard let mode else {
            isRunning = false
            showAlert(on: viewController, title: "Auto", message: "No hay un modo guardado. Selecciona un modo manualmente primero.")
            return
        }

        NyxelCleanupFlow.markReturnedToNyxel()

        if NyxelCleanupFlow.stage == .needsCleaning {
            NyxelActivityLog.record("Auto: limpieza pendiente, limpiando primero...")
            viewController.setOperationProgress("Limpiando sesión anterior...")

            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let result = InjectorService.uninject(game: game)

                DispatchQueue.main.async {
                    if result.success {
                        NyxelCleanupFlow.markCleaningSucceeded(for: game)
                        NyxelCleanupFlow.finishCycle()
                        NyxelActivityLog.record("Auto: limpieza exitosa, continuando con inyección...")
                        self?.runAutoFullInject(bridge: bridge, viewController: viewController, game: game, mode: mode)
                    } else {
                        self?.isRunning = false
                        NyxelActivityLog.record("Auto: limpieza falló — \(result.message)")
                        viewController.setOperationState(.failed("Limpieza falló: \(result.message)"))
                    }
                }
            }
        } else {
            runAutoFullInject(bridge: bridge, viewController: viewController, game: game, mode: mode)
        }
    }

    private func runAutoFullInject(bridge: DavizinBridge, viewController: ViewController, game: DavizinGame, mode: DavizinMode) {
        NyxelActivityLog.record("Auto: inyectando — game=\(game.rawValue) mode=\(mode.id)")
        viewController.setOperationProgress("Inyectando automáticamente...")

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let key = bridge.currentKey
            let hwid = bridge.currentHWID

            guard !key.isEmpty else {
                DispatchQueue.main.async {
                    self?.isRunning = false
                    self?.showAlert(on: viewController, title: "Auto", message: "No hay sesión activa.")
                }
                return
            }

            let result = InjectorService.inject(game: game, mode: mode, key: key, hwid: hwid)

            DispatchQueue.main.async {
                self?.isRunning = false
                if result.success {
                    NyxelActivityLog.record("Auto: inyección exitosa, abriendo juego...")
                    viewController.setOperationState(.succeeded(result.message))
                    DavizinToastCenter.shared.show(title: "Ya se activó", subtitle: mode.displayName, kind: .success)
                    SoundService.shared.playActivationVoice()
                    Self.sendStatusNotification(activated: true, subtitle: mode.displayName)
                    Self.scheduleBackgroundClean(for: game, delay: 300.0)
                    Self.openGame(game, from: viewController)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                        NyxelCleanupFlow.cancelReminder()
                    }
                } else {
                    NyxelActivityLog.record("Auto: inyección falló — \(result.message)")
                    viewController.setOperationState(.failed(result.message))
                    DavizinToastCenter.shared.show(title: "No se pudo activar", subtitle: result.message, kind: .danger)
                }
            }
        }
    }

    private static func scheduleBackgroundClean(for game: DavizinGame, delay: TimeInterval) {
        var bgTask: UIBackgroundTaskIdentifier = .invalid
        bgTask = UIApplication.shared.beginBackgroundTask {
            UIApplication.shared.endBackgroundTask(bgTask)
            bgTask = .invalid
        }

        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + delay) {
            let result = InjectorService.uninject(game: game)
            NyxelCleanupFlow.finishCycle()
            NyxelActivityLog.record("Auto: limpieza automática en background completada")

            if result.success {
                sendStatusNotification(activated: false, subtitle: "Sesión limpiada", delay: 0.5)
            }

            UIApplication.shared.endBackgroundTask(bgTask)
            bgTask = .invalid
        }
    }

    // MARK: - Auto Inject (inject only)

    private func runAutoInject(bridge: DavizinBridge, viewController: ViewController) {
        let game = savedGame()
        let mode = savedMode()

        guard let mode else {
            isRunning = false
            showAlert(on: viewController, title: "Auto", message: "No hay un modo guardado. Selecciona un modo manualmente primero.")
            return
        }

        NyxelActivityLog.record("AutoInject: iniciando flujo automático — game=\(game.rawValue) mode=\(mode.id)")
        viewController.setOperationProgress("Preparando inyección automática...")

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let key = bridge.currentKey
            let hwid = bridge.currentHWID

            guard !key.isEmpty else {
                DispatchQueue.main.async {
                    self?.isRunning = false
                    self?.showAlert(on: viewController, title: "Auto", message: "No hay sesión activa.")
                }
                return
            }

            let result = InjectorService.inject(game: game, mode: mode, key: key, hwid: hwid)

            DispatchQueue.main.async {
                self?.isRunning = false
                if result.success {
                    NyxelActivityLog.record("AutoInject: inyección exitosa, abriendo juego...")
                    viewController.setOperationState(.succeeded(result.message))
                    DavizinToastCenter.shared.show(title: "Ya se activó", subtitle: mode.displayName, kind: .success)
                    SoundService.shared.playActivationVoice()
                    Self.sendStatusNotification(activated: true, subtitle: mode.displayName)
                    Self.openGame(game, from: viewController)
                } else {
                    NyxelActivityLog.record("AutoInject: inyección falló — \(result.message)")
                    viewController.setOperationState(.failed(result.message))
                    DavizinToastCenter.shared.show(title: "No se pudo activar", subtitle: result.message, kind: .danger)
                }
            }
        }
    }

    // MARK: - Auto Clean

    private func runAutoClean(bridge: DavizinBridge, viewController: ViewController) {
        let game = savedGame()

        NyxelCleanupFlow.markReturnedToNyxel()

        guard NyxelCleanupFlow.stage == .needsCleaning else {
            isRunning = false
            showAlert(on: viewController, title: "Auto-Clean", message: "No hay una sesión pendiente de limpiar.")
            return
        }

        NyxelActivityLog.record("AutoClean: limpiando sesión — game=\(game.rawValue)")

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = InjectorService.uninject(game: game)

            DispatchQueue.main.async {
                self?.isRunning = false
                if result.success {
                    NyxelCleanupFlow.markCleaningSucceeded(for: game)
                    NyxelCleanupFlow.finishCycle()
                    NyxelActivityLog.record("AutoClean: limpieza exitosa, abriendo juego...")
                    viewController.setOperationState(.succeeded(result.message))
                    DavizinToastCenter.shared.show(title: "Ya se desactivó", subtitle: "Sesión limpiada", kind: .success)
                    SoundService.shared.playDeactivationVoice()
                    Self.sendStatusNotification(activated: false, subtitle: "Sesión limpiada")
                    Self.openGame(game, from: viewController)
                } else {
                    NyxelActivityLog.record("AutoClean: limpieza falló — \(result.message)")
                    viewController.setOperationState(.failed(result.message))
                    DavizinToastCenter.shared.show(title: "No se pudo desactivar", subtitle: result.message, kind: .danger)
                }
            }
        }
    }

    // MARK: - Helpers

    private func savedGame() -> DavizinGame {
        if let raw = UserDefaults.standard.string(forKey: "dz_last_game"),
           let game = DavizinGame(rawValue: raw) {
            return game
        }
        return .freeFireMax
    }

    private func savedMode() -> DavizinMode? {
        if let id = UserDefaults.standard.string(forKey: "dz_last_mode") {
            return DavizinModeCatalog.mode(id: id)
        }
        return nil
    }

    private static func openGame(_ game: DavizinGame, from viewController: UIViewController) {
        let urls = game.urlSchemes

        func attemptOpen(at index: Int) {
            guard index < urls.count else {
                NyxelActivityLog.record("Auto: no se pudo abrir el juego")
                return
            }
            UIApplication.shared.open(urls[index], options: [:]) { success in
                if success {
                    NyxelCleanupFlow.markGameOpened()
                    NyxelActivityLog.record("Auto: juego abierto — \(game.rawValue)")
                } else {
                    DispatchQueue.main.async { attemptOpen(at: index + 1) }
                }
            }
        }
        attemptOpen(at: 0)
    }

    private func showAlert(on vc: UIViewController, title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        vc.present(alert, animated: true)
    }

    // MARK: - Notificación local (banner glass sobre Free Fire)

    static func sendStatusNotification(activated: Bool, subtitle: String? = nil, delay: TimeInterval = 1.5) {
        let content = UNMutableNotificationContent()
        content.title = activated ? "Opción activada ✓" : "Opción desactivada ✓"
        if let subtitle { content.body = subtitle }
        content.sound = .default

        if !activated,
           Bundle.main.url(forResource: "opcion_desactivada", withExtension: "m4a") != nil {
            content.sound = UNNotificationSound(named: UNNotificationSoundName("opcion_desactivada.m4a"))
        }

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(delay, 0.1), repeats: false)
        let request = UNNotificationRequest(identifier: "nyxel.status.\(UUID().uuidString)", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { error in
            if let error {
                NyxelActivityLog.record("Notificación falló: \(error.localizedDescription)")
            } else {
                NyxelActivityLog.record("Notificación programada: \(content.title) en \(delay)s")
            }
        }
    }
}
