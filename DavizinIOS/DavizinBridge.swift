import UIKit
import LocalAuthentication

/// Conecta el UI de DavizinxIOS con la logica real de Davizin
final class DavizinBridge {

    private weak var vc: ViewController?
    private var countdownTimer: Timer?
    private var remainingSeconds: Int = 0
    private var injectionProgressObserver: NSObjectProtocol?

    deinit {
        countdownTimer?.invalidate()
        if let observer = injectionProgressObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    /// Modo elegido por el usuario. Define que cache_res se inyecta.
    private var selectedMode: DavizinMode?
    /// Holograma pendiente a aplicar tras una inyección exitosa de zona en
    /// el flujo "2 en 1" del rouk3d. Se consume en performInjection.
    private var pendingComboHolo: DavizinMode?

    /// Juego elegido. Define bundle ID y de que slots se descarga.
    private var selectedGame: DavizinGame = .freeFireMax

    /// Credenciales de la sesion actual. Se usan para descargar el cache_res del Worker.
    private var sessionKey: String = ""
    private var sessionHWID: String = ""
    var currentKey: String { sessionKey }
    var currentHWID: String { sessionHWID }
    private var operationInFlight = false

    func connect(to viewController: ViewController) {
        self.vc = viewController
        if let injectionProgressObserver {
            NotificationCenter.default.removeObserver(injectionProgressObserver)
        }
        injectionProgressObserver = NotificationCenter.default.addObserver(
            forName: .nyxelInjectionProgress,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let message = notification.object as? String else { return }
            self?.vc?.setOperationProgress(message)
        }
        // Restaurar el ultimo juego y modo elegidos
        if let g = UserDefaults.standard.string(forKey: "dz_last_game"), let game = DavizinGame(rawValue: g) {
            selectedGame = game
        }
        if let m = UserDefaults.standard.string(forKey: "dz_last_mode"), let mode = DavizinModeCatalog.mode(id: m) {
            selectedMode = mode
        }
        viewController.simulateUIStates = false

        // Login: validar key con Cloudflare
        viewController.onLoginContinue = { [weak self] key in
            self?.handleLogin(key: key)
        }

        // Game selection: el usuario elige y avanza
        viewController.onGameSelected = { [weak self] game in
            self?.selectedGame = game
            UserDefaults.standard.set(game.rawValue, forKey: "dz_last_game")
            self?.vc?.showModeSelectionScreen()
        }

        // Mode selection: guardamos el modo y avanzamos
        viewController.onModeSelected = { [weak self] mode in
            self?.selectedMode = mode
            UserDefaults.standard.set(mode.rawValue, forKey: "dz_last_mode")
            self?.vc?.showOperationScreen()
        }

        // Operaciones reales
        viewController.onOperation = { [weak self] operation in
            self?.handleOperation(operation)
        }

        // Combo 2 en 1: zona + holograma. Se guarda el holograma como
        // 'pendingComboHolo' y se dispara la zona; cuando la zona termine
        // con éxito, performInjection encadena la segunda inyección.
        viewController.onComboInject = { [weak self] zoneMode, holoMode in
            guard let self = self else { return }
            self.pendingComboHolo = holoMode
            self.selectedMode = zoneMode
            UserDefaults.standard.set(zoneMode.rawValue, forKey: "dz_last_mode")
            self.vc?.showOperationScreen()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
                self?.handleOperation(.inject)
            }
        }

        viewController.onFreeFireLookup = { [weak self] uid, region in
            self?.lookupFreeFireStats(uid: uid, region: region)
        }
        viewController.onFreeFireAsset = { [weak self] itemID, completion in
            guard let self else {
                completion(nil)
                return
            }
            self.loadFreeFireAsset(itemID: itemID, completion: completion)
        }
        viewController.onFreeFirePlayerInfo = { [weak self] uid, region, completion in
            guard let self, !self.sessionKey.isEmpty, !self.sessionHWID.isEmpty else {
                completion(nil)
                return
            }
            FreeFireStatsService.shared.lookup(uid: uid, region: region, key: self.sessionKey, hwid: self.sessionHWID) { result in
                switch result {
                case .success(let s):
                    let info: [String: Any] = [
                        "basicInfo": [
                            "accountId": s.uid,
                            "nickname": s.nickname ?? "",
                            "level": s.level ?? "",
                            "region": s.region ?? ""
                        ],
                        "profileInfo": [
                            "avatarId": s.avatarID ?? "",
                            "clothes": s.clothesIDs
                        ]
                    ]
                    completion(info)
                case .failure:
                    completion(nil)
                }
            }
        }
        viewController.onFreeFireBanCheck = { [weak self] uid, completion in
            guard let self else {
                completion(.failure(NSError(domain: "FreeFireBanCheck", code: 1, userInfo: [NSLocalizedDescriptionKey: "La sesión de Nyxel no está disponible."])))
                return
            }
            self.checkFreeFireBanStatus(uid: uid, completion: completion)
        }

        viewController.onLogout = { [weak self] in
            self?.sessionKey = ""
            self?.sessionHWID = ""
            self?.countdownTimer?.invalidate()
            self?.remainingSeconds = 0
            KeyValidator.clearSession()
            NyxelActivityLog.record("Sesión cerrada por el usuario")
        }

        viewController.onClose = {
            // Nada - no cerramos
        }
    }

    // MARK: - Login

    private func handleLogin(key: String) {
        guard TamperGuard.shared.verify() else {
            vc?.setLoginChecking(false)
            return
        }

        vc?.setLoginChecking(true)

        let upperKey = key.uppercased()
        NyxelActivityLog.record("handleLogin iniciado — build=\(KeyValidator.getAppBuild())")

        KeyValidator.validate(key: upperKey) { [weak self] success, message, remaining, notice in
            NyxelActivityLog.record("Login resultado: success=\(success), remaining=\(remaining), msg=\(message ?? "(nil)")")
            self?.vc?.setLoginChecking(false)

            if success && remaining > 0 {
                NyxelActivityLog.record("Key validada")
                self?.vc?.setLoginStatus("Acceso concedido ✓", success: true)
                self?.remainingSeconds = remaining
                self?.vc?.setAccountSession(key: upperKey, remainingSeconds: remaining, countryCode: KeyValidator.lastCountryCode)

                self?.sessionKey = upperKey
                self?.sessionHWID = KeyValidator.getDeviceHWID()

                KeyValidator.fetchHoloModes(key: upperKey) { ok in
                    if !ok {
                        NyxelActivityLog.record("HoloModes post-login: fallo persistente, usuario verá 'SIN ACCESO' hasta reintentar en pestaña Extras")
                    }
                }

                self?.startCountdown()

                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    if let notice = notice, !notice.isEmpty {
                        self?.vc?.showNotice(notice) {
                            self?.continueAfterLogin()
                        }
                    } else {
                        self?.continueAfterLogin()
                    }
                }
            } else {
                if KeyValidator.lastValidationWasVersionUnavailable {
                    NyxelActivityLog.record("Build \(KeyValidator.getAppBuild()) rechazado por el Worker — actualizar allowed_app_builds")
                    self?.vc?.setLoginStatus("Versión no disponible", success: false)
                    self?.showVersionUnavailableAlert()
                } else {
                    self?.vc?.setLoginStatus(message ?? "Key invalida", success: false)
                }
            }
        }
    }

    private func lookupFreeFireStats(uid: String, region: String) {
        guard !sessionKey.isEmpty, !sessionHWID.isEmpty else {
            vc?.setFreeFireLookupState(loading: false, message: "Inicia sesión en Nyxel para consultar estadísticas.", success: false)
            return
        }
        vc?.setFreeFireLookupState(loading: true, message: "Validando sesión y consultando…", success: false)
        FreeFireStatsService.shared.lookup(uid: uid, region: region, key: sessionKey, hwid: sessionHWID) { [weak self] result in
            guard let self else { return }
            switch result {
            case .success(let summary):
                NyxelActivityLog.record("Consulta de estadísticas de Free Fire")
                self.vc?.setFreeFireLookupSummary(summary)
            case .failure(let error):
                self.vc?.setFreeFireLookupState(loading: false, message: error.localizedDescription, success: false)
            }
        }
    }

    private func loadFreeFireAsset(itemID: String, completion: @escaping (UIImage?) -> Void) {
        guard !sessionKey.isEmpty, !sessionHWID.isEmpty else {
            completion(nil)
            return
        }
        FreeFireStatsService.shared.loadAsset(itemID: itemID, key: sessionKey, hwid: sessionHWID, completion: completion)
    }

    private func checkFreeFireBanStatus(
        uid: String,
        completion: @escaping (Result<FreeFireBanCheck, Error>) -> Void
    ) {
        guard !sessionKey.isEmpty, !sessionHWID.isEmpty else {
            DispatchQueue.main.async {
                completion(.failure(NSError(domain: "FreeFireBanCheck", code: 2, userInfo: [NSLocalizedDescriptionKey: "Inicia sesión en Nyxel para consultar el estado de la cuenta."])))
            }
            return
        }
        FreeFireStatsService.shared.checkBanStatus(uid: uid, key: sessionKey, hwid: sessionHWID) { [weak self] result in
            if case .success = result {
                NyxelActivityLog.record("Consulta Ban Check de Free Fire")
            }
            self?.vc?.view.setNeedsLayout()
            completion(result)
        }
    }

    private func continueAfterLogin() {
        if NyxelAutoInjectCoordinator.shared.hasPending(), let vc = self.vc {
            vc.showOperationScreen()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak self] in
                guard let self else { return }
                NyxelAutoInjectCoordinator.shared.executeAfterLogin(bridge: self, viewController: vc)
            }
            return
        }
        vc?.showGameSelectionScreen()
    }

    // MARK: - Operaciones

    /// External usa Remote Pairing/RSD/AirLift como ruta primaria en iOS 27.
    /// Tener un registro guardado no es una elevación de privilegios: solo indica
    /// que el canal soportado para operaciones de archivos puede intentarse.
    private static var airLiftRouteAvailable: Bool {
        NixelAirLiftFileChannel.isAvailable
    }

    private func performInjection(game: DavizinGame, mode: DavizinMode, key: String, hwid: String) {
        let gameLabel = game == .freeFireMax ? "FF Max" : "FF Normal"
        NyxelActivityLog.record("Bridge: performInjection — juego=\(gameLabel) modo=\(mode.id) instalado=\(NyxelInstalledGames.isInstalled(for: game))")
        let device = NyxelDeviceInfo.versionTuple
        let pairingRequired = NyxelSupportPolicy.requiresPairingTunnel(
            major: device.major, minor: device.minor,
            patch: device.patch, build: NyxelSupportPolicy.currentBuild
        )
        let kernelOffsetsSupported = NyxelSupportPolicy.supportsKernelOffsets(
            major: device.major, minor: device.minor
        )

        let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
        let ipaBuild = Bundle.main.object(forInfoDictionaryKey: "NyxelBuildNumber") as? String
            ?? Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        NyxelActivityLog.record("========== BRIDGE INJECTION TRACE ==========")
        NyxelActivityLog.record("DIAG appVersion=\(appVersion) IPA#\(ipaBuild) system=\(NyxelSupportPolicy.currentSystemDescription) game=\(game.rawValue) mode=\(mode.displayName)")
        NyxelActivityLog.record("DIAG pairingRequired=\(pairingRequired) airLiftAvailable=\(Self.airLiftRouteAvailable) kernelOffsets=\(kernelOffsetsSupported)")

        vc?.setOperationState(.injecting)

        let wantsHybrid = mode.accessTier.lowercased() == "hybrid"
            || mode.id.lowercased().contains("hybrid")
            || mode.label.lowercased().contains("hybrid")

        guard kernelOffsetsSupported || Self.airLiftRouteAvailable else {
            let message = "Offsets de kernel validados solo hasta iOS 27.x; agrega pairing AirLift para iOS \(device.major).\(device.minor)."
            NyxelActivityLog.record("DIAG BLOCKED: \(message)")
            DispatchQueue.main.async {
                self.operationInFlight = false
                self.vc?.setOperationState(.failed(message))
            }
            return
        }

        let injectNow: () -> Void = { [weak self] in
            guard let self = self else { return }
            DispatchQueue.global(qos: .userInitiated).async {
                if pairingRequired {
                    NyxelActivityLog.record("iOS 27+: per-container grants via worse_query (sin kernel exploit)")
                } else if sandbox_access_is_active() != 0 {
                    NyxelActivityLog.record("Sandbox ya activo, omitiendo kexploit")
                } else {
                    NyxelActivityLog.record("Sandbox no activo, ejecutando kexploit...")
                    let exploitResult = kexploit_opa334()
                    guard exploitResult == 0 else {
                        let code = abs(exploitResult)
                        let message = "KXP-\(code) — \(Self.kxpDetail(code))"
                        NyxelActivityLog.record("Exploit pre-inyección falló (\(message)); se detiene antes de MCM/bad_query")
                        DispatchQueue.main.async {
                            self.operationInFlight = false
                            self.vc?.setOperationState(.failed(message))
                        }
                        return
                    }

                    let selfProc = proc_self()
                    let escapeResult = sandbox_escape(selfProc)
                    let sandboxActive = sandbox_access_is_active() != 0
                    NyxelActivityLog.record("Exploit pre-inyección: sandbox_escape=\(escapeResult), activo=\(sandboxActive)")

                    guard escapeResult == 0 && sandboxActive else {
                        let message = "SBX-001 — El exploit terminó, pero el sandbox escape no quedó activo (\(escapeResult))."
                        DispatchQueue.main.async {
                            self.operationInFlight = false
                            self.vc?.setOperationState(.failed(message))
                        }
                        return
                    }
                }

                let result = InjectorService.inject(game: game, mode: mode, key: key, hwid: hwid)
                if result.success && mode.oneTime {
                    self.consumeOneTimeMode(mode: mode, key: key, hwid: hwid, result: result)
                } else if result.success, let holoNext = self.pendingComboHolo {
                    // Combo 2 en 1: la zona ya se escribió. Ahora toca el holograma.
                    // La escritura del holograma va a otro path (shaders...) así que
                    // no sobreescribe la zona recién aplicada.
                    self.pendingComboHolo = nil
                    NyxelActivityLog.record("Combo 2en1: zona=\(mode.id) OK — ahora aplicando holo=\(holoNext.id)")
                    DispatchQueue.main.async {
                        self.vc?.setOperationState(.injecting)
                    }
                    self.selectedMode = holoNext
                    DispatchQueue.global(qos: .userInitiated).async {
                        let holoResult = InjectorService.inject(game: game, mode: holoNext, key: key, hwid: hwid)
                        DispatchQueue.main.async {
                            self.hapticFeedback(success: holoResult.success)
                            self.operationInFlight = false
                            if holoResult.success {
                                let combined = "\(mode.displayName) + \(holoNext.displayName) aplicados"
                                self.vc?.setOperationState(.succeeded(combined))
                                DavizinToastCenter.shared.show(title: "Combo 2 en 1 activo", subtitle: combined, kind: .success)
                            } else {
                                // La zona sí quedó; solo falló el holograma.
                                self.vc?.setOperationState(.succeeded("\(mode.displayName) aplicado; el holograma falló: \(holoResult.message)"))
                                DavizinToastCenter.shared.show(title: "Holograma no aplicado", subtitle: holoResult.message, kind: .danger)
                            }
                        }
                    }
                } else {
                    self.pendingComboHolo = nil
                    DispatchQueue.main.async {
                        self.hapticFeedback(success: result.success)
                        self.operationInFlight = false
                        self.vc?.setOperationState(result.success ? .succeeded(result.message) : .failed(result.message))
                        if result.success {
                            DavizinToastCenter.shared.show(title: "Ya se activó", subtitle: mode.displayName, kind: .success)
                        } else {
                            DavizinToastCenter.shared.show(title: "No se pudo activar", subtitle: result.message, kind: .danger)
                        }
                    }
                }
            }
        }

        let requiresRSDLoopback = wantsHybrid
        guard requiresRSDLoopback else {
            injectNow()
            return
        }

        NixelHybridCoordinator.startForAirLift { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success:
                NyxelActivityLog.record("Hybrid verificado; ruta TCP RSD alcanzable")
                injectNow()
            case .failure(let error):
                let message = "Inyección detenida: el loopback RSD no está listo. \(error.localizedDescription)"
                NyxelActivityLog.record(message)
                DispatchQueue.main.async {
                    self.hapticFeedback(success: false)
                    self.operationInFlight = false
                    self.vc?.setOperationState(.failed(message))
                }
            }
        }
    }

    private func consumeOneTimeMode(mode: DavizinMode, key: String, hwid: String, result: InjectorResult) {
        guard let url = NyxelStringShield.workerURL(NyxelStringShield.workerHostDZ, path: NyxelStringShield.pathConsumeMode) else {
            operationInFlight = false
            vc?.setOperationState(.failed("NYX-002 — No se pudo confirmar la operación con el Worker."))
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        KeyValidator.applySecurityHeaders(to: &request)
        request.httpBody = try? JSONSerialization.data(withJSONObject: ["key": key, "hwid": hwid, "mode": mode.id])
        URLSession(configuration: .ephemeral).dataTask(with: request) { [weak self] data, response, _ in
            let ok = (response as? HTTPURLResponse)?.statusCode == 200 && ((try? JSONSerialization.jsonObject(with: data ?? Data()) as? [String: Any])?["success"] as? Bool == true)
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.hapticFeedback(success: ok)
                if ok { DavizinModeCatalog.markConsumed(mode.id) }
                self.operationInFlight = false
                self.vc?.setOperationState(ok ? .succeeded(result.message) : .failed("La inyección se realizó, pero no se pudo confirmar el consumo del modo. No vuelvas a intentarlo hasta revisar la conexión."))
                if ok {
                    DavizinToastCenter.shared.show(title: "Ya se activó", subtitle: mode.displayName, kind: .success)
                } else {
                    DavizinToastCenter.shared.show(title: "Activado con advertencia", subtitle: "No se confirmó el consumo del modo", kind: .warning)
                }
            }
        }.resume()
    }

    private func handleOperation(_ operation: DavizinOperationKind) {
        guard !operationInFlight else {
            vc?.setOperationState(.failed("NYX-006 — Ya hay una operación en curso."))
            return
        }
        if operation == .inject && NyxelCleanupFlow.hasPendingWork {
            NyxelCleanupFlow.markReturnedToNyxel()
            NyxelActivityLog.record("Multi-inject: inyección adicional con limpieza pendiente")
        }
        if operation == .clean {
            guard NyxelCleanupFlow.hasPendingWork else {
                vc?.setOperationState(.failed("No hay una limpieza pendiente que pueda confirmarse."))
                return
            }
            if let pendingGame = NyxelCleanupFlow.game { selectedGame = pendingGame }
            operationInFlight = true
            executeAuthorizedOperation(.clean)
            return
        }
        guard !sessionKey.isEmpty else {
            vc?.setOperationState(.failed("NYX-001 — Sesión no autorizada."))
            return
        }

        operationInFlight = true
        vc?.setOperationState(.checking)
        let key = sessionKey
        KeyValidator.validate(key: key) { [weak self] success, message, remaining, _ in
            guard let self else { return }
            guard success && remaining > 0 else {
                self.operationInFlight = false
                NyxelActivityLog.record("Operación bloqueada: key no autorizada — \(message)")
                self.vc?.setOperationState(.failed(message ?? "La key ya no está autorizada."))
                return
            }
            self.remainingSeconds = remaining
            self.vc?.setAccountSession(key: key, remainingSeconds: remaining)
            self.executeAuthorizedOperation(operation)
        }
    }

    private func executeAuthorizedOperation(_ operation: DavizinOperationKind) {
        switch operation {

        case .runExploit:
            vc?.setOperationState(.running)
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                guard let self else { return }

                let version = NyxelDeviceInfo.versionTuple
                let pairingRequired = NyxelSupportPolicy.requiresPairingTunnel(
                    major: version.major, minor: version.minor,
                    patch: version.patch, build: NyxelSupportPolicy.currentBuild
                )

                if !NyxelSupportPolicy.supportsKernelOffsets(
                    major: version.major,
                    minor: version.minor
                ) {
                    let message = "Offsets de kernel validados solo hasta iOS 27.x; no se ejecutó el exploit en iOS \(version.major).\(version.minor)."
                    NyxelActivityLog.record(message)
                    DispatchQueue.main.async {
                        self.operationInFlight = false
                        self.vc?.setOperationState(.failed(message))
                    }
                    return
                }

                if pairingRequired {
                    NyxelActivityLog.record("iOS 27+: preparación omitida (per-container grants se obtienen en inyección)")
                    DispatchQueue.main.async {
                        self.operationInFlight = false
                        self.vc?.setOperationState(.idle)
                    }
                    return
                }

                if sandbox_access_is_active() != 0 {
                    NyxelActivityLog.record("Sandbox ya activo, exploit innecesario")
                    DispatchQueue.main.async {
                        self.operationInFlight = false
                        self.vc?.setOperationState(.succeeded("Sandbox ya activo ✓"))
                        DavizinToastCenter.shared.show(title: "Entorno listo", subtitle: "Sandbox ya activo", kind: .success)
                    }
                    return
                }

                NyxelActivityLog.record("Iniciando kexploit_opa334...")

                let exploitResult = kexploit_opa334()
                guard exploitResult == 0 else {
                    let code = abs(exploitResult)
                    let detail = Self.kxpDetail(code)
                    NyxelActivityLog.record("kexploit_opa334 falló: code \(code) — \(detail)")
                    DispatchQueue.main.async {
                        self.operationInFlight = false
                        self.vc?.setOperationState(.failed("KXP-\(code) — \(detail)"))
                        DavizinToastCenter.shared.show(title: "Entorno no preparado", subtitle: detail, kind: .danger)
                    }
                    return
                }

                NyxelActivityLog.record("kexploit exitoso, ejecutando sandbox_escape...")
                let selfProc = proc_self()
                let escapeResult = sandbox_escape(selfProc)
                let active = sandbox_access_is_active() != 0
                NyxelActivityLog.record("sandbox_escape return=\(escapeResult), activo: \(active)")

                DispatchQueue.main.async {
                    self.operationInFlight = false
                    self.hapticFeedback(success: active)
                    self.vc?.setOperationState(active
                        ? .succeeded("Sistema preparado ✓")
                        : .failed("SBX-001 — Sandbox escape no verificado."))
                    if active {
                        DavizinToastCenter.shared.show(title: "Entorno listo", kind: .success)
                    } else {
                        DavizinToastCenter.shared.show(title: "Entorno no preparado", subtitle: "Sandbox escape no verificado", kind: .danger)
                    }
                }
            }

        case .inject:
            authenticateForInjection { [weak self] allowed in
                guard let self else { return }
                guard allowed else {
                    self.operationInFlight = false
                    self.vc?.setOperationState(.failed("NYX-008 — Autenticación cancelada."))
                    return
                }
                self.startInjectionFlow()
            }

        case .clean:
            vc?.setOperationState(.cleaning)
            let game = selectedGame
            let mode = selectedMode
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                guard let self = self else { return }
                let result: InjectorResult
                // Si hay más de un modo activo (combo 2 en 1 zona+holograma, o
                // inyecciones encadenadas), limpiar TODO — no solo el último.
                // Antes esto dejaba la zona aplicada cuando el usuario limpiaba
                // tras un combo.
                let activeCount = InjectorService.activeInjectionCount(for: game)
                if activeCount > 1 {
                    NyxelActivityLog.record("Clean: \(activeCount) modos activos, limpiando TODOS (combo 2en1 detectado)")
                    result = InjectorService.uninject(game: game)
                } else if let mode {
                    result = InjectorService.uninjectMode(game: game, mode: mode)
                } else {
                    result = InjectorService.uninject(game: game)
                }
                DispatchQueue.main.async {
                    self.hapticFeedback(success: result.success)
                    self.operationInFlight = false
                    if result.success {
                        if InjectorService.activeInjectionCount(for: game) == 0 {
                            NyxelCleanupFlow.markCleaningSucceeded(for: game)
                        }
                    }
                    self.vc?.setOperationState(
                        result.success
                            ? .succeeded(result.message)
                            : .failed(result.message)
                    )
                    if result.success {
                        DavizinToastCenter.shared.show(title: "Ya se desactivó", subtitle: result.message, kind: .success)
                    } else {
                        DavizinToastCenter.shared.show(title: "No se pudo desactivar", subtitle: result.message, kind: .danger)
                    }
                }
            }
        }
    }

    private func authenticateForInjection(completion: @escaping (Bool) -> Void) {
        guard UserDefaults.standard.bool(forKey: "nyxel.biometric.enabled") else {
            completion(true)
            return
        }
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            completion(false)
            return
        }
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Confirma para ejecutar Inject en Nyxel") { success, _ in
            DispatchQueue.main.async { completion(success) }
        }
    }

    private func startInjectionFlow() {
            guard let mode = selectedMode else {
                vc?.setOperationState(.failed("No hay un modo disponible en el Worker."))
                return
            }
            let game = selectedGame
            let key = sessionKey
            let hwid = sessionHWID
            if mode.oneTime && !mode.consumed {
                vc?.showNotice("⚠️ Modo de uso único\n\nUna vez completado correctamente, este modo se consumirá definitivamente para esta key. ¿Deseas continuar?") { [weak self] in
                    self?.vc?.showNotice("🔴 Confirmación final\n\nEsta acción consumirá permanentemente el modo y no se puede deshacer. ¿Confirmas la inyección?") { [weak self] in
                        self?.performInjection(game: game, mode: mode, key: key, hwid: hwid)
                    }
                }
            } else {
                performInjection(game: game, mode: mode, key: key, hwid: hwid)
            }
    }

    private func showVersionUnavailableAlert() {
        let build = KeyValidator.getAppBuild()
        let alert = UIAlertController(
            title: "Versión no disponible",
            message: "Esta versión de la app (build \(build)) no está autorizada por el servidor. Ve a la configuración del Worker → Builds permitidos y agrega el build \(build).",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Entendido", style: .default))
        vc?.present(alert, animated: true)
    }

    // MARK: - Countdown

    private func startCountdown() {
        countdownTimer?.invalidate()
        // Pintar de inmediato al arrancar
        vc?.setCountdownText(countdownString())
        vc?.setCountdownColor(countdownColor())
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if self.remainingSeconds > 0 {
                self.remainingSeconds -= 1
            }
            // Actualizar el contador visible en el header cada segundo
            self.vc?.setCountdownText(self.countdownString())
            self.vc?.setCountdownColor(self.countdownColor())
            self.vc?.setAccountSession(key: self.sessionKey, remainingSeconds: self.remainingSeconds)
        }
    }

    func countdownString() -> String {
        let d = remainingSeconds / 86400
        let h = (remainingSeconds % 86400) / 3600
        let m = (remainingSeconds % 3600) / 60
        let s = remainingSeconds % 60
        if d > 0 { return String(format: "⏳ %dd %02dh %02dm %02ds", d, h, m, s) }
        return String(format: "⏳ %02d:%02d:%02d", h, m, s)
    }

    /// Color del contador segun el tiempo restante.
    private func countdownColor() -> UIColor {
        AppTheme.countdownColor(remainingSeconds: remainingSeconds)
    }

    static func kxpDetail(_ code: Int32) -> String {
        switch code {
        case 2:  return "Versión iOS no soportada"
        case 11: return "IOSurface create falló"
        case 12: return "Memory entry falló"
        case 13: return "VM map falló (phys)"
        case 21: return "VM alloc falló (pe_v1)"
        case 22: return "Memory entry falló (pe_v1)"
        case 23: return "Port dealloc falló (pe_v1)"
        case 24: return "Timeout pe_v1 (race no ganó en 90s)"
        case 25: return "Timeout global (dispatch timer expiró)"
        case 31: return "VM alloc falló (pe_v2)"
        case 32: return "VM alloc search falló (pe_v2)"
        case 33: return "Memory entry falló (pe_v2)"
        case 34: return "Timeout pe_v2 (race no ganó en 600s)"
        case 41: return "Socket corrupt getsockopt falló"
        case 51: return "Control setsockopt falló"
        case 52: return "Target setsockopt falló"
        case 53: return "Dirección kernel inválida"
        case 54: return "Lectura excede tamaño"
        case 55: return "Lectura kernel getsockopt falló"
        case 56: return "Escritura kernel setsockopt falló"
        case 61: return "Socket addr no encontrado"
        case 62: return "Kernel base no encontrado (scan agotado)"
        case 65: return "PCB de control inválido"
        case 66: return "Puntero pcbinfo inválido (offsets incorrectos?)"
        case 67: return "ipi_zone inválido (offsets incorrectos?)"
        case 81: return "OOB read VM map falló"
        case 82: return "OOB write VM map falló"
        default:
            if code >= 7100 && code < 7200 {
                let kr = code - 7100
                return "Race VM map falló (kr=\(kr))"
            }
            return "No se pudo preparar el entorno"
        }
    }

    /// Vibracion segun resultado: exito (suave) o error (fuerte).
    private func hapticFeedback(success: Bool) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(success ? .success : .error)
    }

}
