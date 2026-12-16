import SwiftUI
import UIKit
import LocalAuthentication

/// Puente entre la UI NyxelV2 (SwiftUI) y los servicios reales de inyeccion.
/// Reemplaza el codigo simulado de NyxelPreflightSheet y NyxelHome.
final class NyxelV2Bridge: ObservableObject {
    static let shared = NyxelV2Bridge()

    @Published var sessionKey: String = ""
    @Published var sessionHWID: String = ""
    @Published var remainingSeconds: Int = 0
    @Published var isLoggedIn: Bool = false
    @Published var isMaintenance: Bool = false
    @Published var maintenanceMessage: String = ""
    @Published var selectedGame: DavizinGame = .freeFireMax
    @Published var selectedMode: DavizinMode?
    /// Holograma elegido en la ruleta del visor. Vive aquí para que cualquier
    /// botón de INYECTAR (visor 3D o Preflight) encadene el holo tras el modo.
    @Published var selectedHoloId: String = ""
    @Published var operationState: NyxelV2OperationState = .idle
    @Published var isInjected: Bool = false
    @Published var modesVersion: Int = 0
    @Published var isAutoLogging: Bool = false
    /// Anuncio activo a mostrar (tarjeta glass) justo tras entrar con la key.
    /// Se limpia al cerrarlo. Solo se setea en login manual, no en refresh.
    @Published var pendingNotice: KeyNotice?

    func dismissNotice() { pendingNotice = nil }

    private static let savedKeyUD = "dz_session_key"
    private var countdownTimer: Timer?
    private var operationInFlight = false

    /// Control anti-trampa de segundo plano: si la app pasa más de este tiempo
    /// en background, al volver se cierra la sesión y se obliga a re-loguear
    /// (lo que revalida la key contra el servidor). Así nadie sigue inyectando
    /// con una key ya vencida sólo por dejar la app abierta en 2º plano.
    private static let maxBackgroundSeconds: TimeInterval = 600
    private var backgroundedAt: Date?
    private var lifecycleObservers: [NSObjectProtocol] = []

    private init() {
        if let g = UserDefaults.standard.string(forKey: "dz_last_game"),
           let game = DavizinGame(rawValue: g) {
            selectedGame = game
        }
        if let m = UserDefaults.standard.string(forKey: "dz_last_mode") {
            selectedMode = DavizinModeCatalog.mode(id: m)
        }
        attemptAutoLogin()
        registerBackgroundWatchdog()
    }

    /// Observa el ciclo de vida de la app para aplicar el cierre de sesión por
    /// inactividad en segundo plano. Se mide por reloj de pared (comparando
    /// timestamps) porque iOS suspende los Timer mientras la app está en
    /// background; por eso la verificación se hace al volver a primer plano.
    private func registerBackgroundWatchdog() {
        let nc = NotificationCenter.default
        let bg = nc.addObserver(forName: UIApplication.didEnterBackgroundNotification,
                                object: nil, queue: .main) { [weak self] _ in
            self?.backgroundedAt = Date()
        }
        let fg = nc.addObserver(forName: UIApplication.willEnterForegroundNotification,
                                object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            let since = self.backgroundedAt
            self.backgroundedAt = nil
            guard self.isLoggedIn else { return }
            if let since, Date().timeIntervalSince(since) >= Self.maxBackgroundSeconds {
                NyxelActivityLog.record("V2Bridge: sesión cerrada por inactividad en segundo plano (>10 min)")
                self.logout()
                return
            }
            // Volvió dentro del límite: re-validar para refrescar tier/holos/tiempo
            // (ej. si el admin cambió la key de Davizin a Basic mientras no estaba).
            self.refreshSession()
        }
        lifecycleObservers = [bg, fg]
    }

    private func attemptAutoLogin() {
        guard let saved = UserDefaults.standard.string(forKey: Self.savedKeyUD),
              !saved.isEmpty else { return }
        isAutoLogging = true
        login(key: saved) { [weak self] success, _ in
            guard let self else { return }
            self.isAutoLogging = false
            if !success {
                UserDefaults.standard.removeObject(forKey: Self.savedKeyUD)
            }
        }
    }

    // MARK: - Login

    func login(key: String, completion: @escaping (Bool, String?) -> Void) {
        let upperKey = key.uppercased()
        let v = NyxelDeviceInfo.versionTuple
        let method = NyxelSupportPolicy.requiresPairingTunnel(major: v.major, minor: v.minor, patch: v.patch, build: NyxelSupportPolicy.currentBuild) ? "AirLift" : "MCM"
        NyxelActivityLog.record("V2Bridge: login iniciado — build=\(KeyValidator.getAppBuild()) iOS=\(NyxelDeviceInfo.osVersion) device=\(NyxelDeviceInfo.displayMachineName) método=\(method)")
        NyxelLogStore.shared.append(.info, "Login · build \(KeyValidator.getAppBuild()) · iOS \(NyxelDeviceInfo.osVersion) · \(method)")

        KeyValidator.validate(key: upperKey) { [weak self] success, message, remaining, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                if KeyValidator.maintenanceOn {
                    self.isMaintenance = true
                    self.maintenanceMessage = KeyValidator.maintenanceMessage.isEmpty ? "Nyxel está en mantenimiento. Vuelve en un rato — tu tiempo no corre." : KeyValidator.maintenanceMessage
                    NyxelLogStore.shared.append(.warn, "Mantenimiento · \(self.maintenanceMessage)")
                    completion(false, nil)
                    return
                }
                self.isMaintenance = false
                if success && remaining > 0 {
                    self.sessionKey = upperKey
                    self.sessionHWID = KeyValidator.getDeviceHWID()
                    self.remainingSeconds = remaining
                    self.isLoggedIn = true
                    UserDefaults.standard.set(upperKey, forKey: Self.savedKeyUD)

                    NyxelAuthorizationState.shared.bind(
                        key: upperKey,
                        hwid: KeyValidator.getDeviceHWID()
                    )

                    self.startCountdown()
                    let modeCount = DavizinModeCatalog.enabledModes(for: self.selectedGame).count
                    let fileCount = KeyValidator.cachedFiles.count
                    NyxelActivityLog.record("V2Bridge: sesión activa — \(remaining)s restantes, \(modeCount) modos, \(fileCount) archivos")
                    NyxelLogStore.shared.append(.info, "Sesión activa · \(modeCount) modos · \(fileCount) archivos · \(remaining)s")
                    if fileCount == 0 {
                        NyxelLogStore.shared.append(.warn, "Worker no envió archivos — verifica el catálogo")
                    }
                    self.modesVersion += 1
                    // Anuncio glass: si el Worker devolvió un aviso activo, lo
                    // dejamos pendiente para que NyxelHome lo muestre al entrar,
                    // antes de los modos. Solo en login manual (no en refresh).
                    if let n = KeyValidator.lastNotice,
                       ((n.body ?? "").isEmpty == false || (n.title ?? "").isEmpty == false) {
                        self.pendingNotice = n
                    }
                    completion(true, nil)
                } else {
                    let errMsg: String
                    if KeyValidator.lastValidationWasVersionUnavailable {
                        errMsg = "Versión no disponible (build \(KeyValidator.getAppBuild()))"
                    } else {
                        errMsg = message ?? "Key inválida"
                    }
                    NyxelLogStore.shared.append(.error, "Login fallido · \(errMsg)")
                    completion(false, errMsg)
                }
            }
        }
    }

    /// Re-valida la key actual y refresca modos/archivos/remaining sin
    /// cerrar sesión. Usado por el menú "Actualizar datos".
    @Published var isRefreshing: Bool = false
    private var lastRefreshAt: Date = .distantPast
    /// Token de generación del auto-refresco. Cada refresh nuevo (o un logout)
    /// lo incrementa y así cualquier sondeo en vuelo se autocancela.
    private var refreshGeneration: Int = 0
    func refreshSession() {
        guard !sessionKey.isEmpty else { return }
        // Debounce: ignorar taps dobles si ya hay uno en curso o si hace
        // menos de 2s del último.
        if isRefreshing { return }
        if Date().timeIntervalSince(lastRefreshAt) < 2.0 { return }
        lastRefreshAt = Date()
        isRefreshing = true
        refreshGeneration &+= 1
        let gen = refreshGeneration
        let tierAtTap = KeyValidator.currentTier
        NyxelLogStore.shared.append(.info, "Actualizar datos · refrescando catálogo")
        KeyValidator.validate(key: sessionKey) { [weak self] success, message, remaining, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isRefreshing = false
                if success && remaining > 0 {
                    self.remainingSeconds = remaining
                    self.modesVersion += 1
                    let fileCount = KeyValidator.cachedFiles.count
                    let modeCount = DavizinModeCatalog.enabledModes(for: self.selectedGame).count
                    NyxelLogStore.shared.append(.info, "Catálogo actualizado · \(modeCount) modos · \(fileCount) archivos · \(remaining)s")
                    // Auto-refresco silencioso: el cambio de tier vive en
                    // Cloudflare KV, que puede tardar hasta ~medio minuto en
                    // propagarse. En vez de que el usuario tenga que picarle
                    // varias veces, seguimos revalidando solos por ~36s hasta
                    // que el servidor entregue el tier nuevo. KeyValidator sube
                    // modesVersion y refresca los holos en cuanto lo detecta.
                    // Sin spinner: el usuario no ve nada, solo se resuelve solo.
                    self.pollForTierPropagation(generation: gen, tierAtTap: tierAtTap, attemptsLeft: 9)
                } else {
                    NyxelLogStore.shared.append(.warn, "No se pudo actualizar: \(message ?? "error")")
                }
            }
        }
    }

    /// Re-valida en segundo plano a intervalos para atrapar la propagación
    /// tardía del tier en KV. Solo un validate EXITOSO con un tier distinto al
    /// del momento del tap detiene el sondeo; un fallo transitorio de red no
    /// cuenta como cambio (sigue sondeando). Se autocancela si llega un refresh
    /// más nuevo (cambia refreshGeneration) o si la sesión se cerró.
    private func pollForTierPropagation(generation gen: Int, tierAtTap: String, attemptsLeft: Int) {
        guard attemptsLeft > 0, !sessionKey.isEmpty, isLoggedIn else { return }
        // El primer validate ya pudo verlo (propagación rápida): nada que hacer.
        if KeyValidator.currentTier != tierAtTap { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.0) { [weak self] in
            guard let self, gen == self.refreshGeneration, self.isLoggedIn, !self.sessionKey.isEmpty else { return }
            KeyValidator.validate(key: self.sessionKey) { [weak self] success, _, remaining, _ in
                DispatchQueue.main.async {
                    guard let self, gen == self.refreshGeneration, self.isLoggedIn else { return }
                    if success && remaining > 0 {
                        self.remainingSeconds = remaining
                        if KeyValidator.currentTier != tierAtTap {
                            // Propagó: KeyValidator ya subió modesVersion → holos
                            // actualizados. Fin del sondeo.
                            NyxelLogStore.shared.append(.info, "Auto-refresco · tier propagó \(tierAtTap) → \(KeyValidator.currentTier)")
                            return
                        }
                    }
                    self.pollForTierPropagation(generation: gen, tierAtTap: tierAtTap, attemptsLeft: attemptsLeft - 1)
                }
            }
        }
    }

    func logout() {
        refreshGeneration &+= 1  // cancela cualquier auto-refresco en vuelo
        countdownTimer?.invalidate()
        countdownTimer = nil
        sessionKey = ""
        sessionHWID = ""
        remainingSeconds = 0
        isLoggedIn = false
        operationInFlight = false
        selectedMode = nil
        isInjected = false
        operationState = .idle
        UserDefaults.standard.removeObject(forKey: Self.savedKeyUD)
        KeyValidator.clearSession()
        NyxelAuthorizationState.shared.clear()
        NyxelCleanupFlow.finishCycle()
        NyxelActivityLog.record("V2Bridge: sesion cerrada")
    }

    // MARK: - Pre-flight checks (reales)

    struct PreflightResult {
        var licenseOk: Bool = false
        var licenseDetail: String = ""
        var envOk: Bool = false
        var envDetail: String = ""
        var gameOk: Bool = false
        var gameDetail: String = ""
        var allPassed: Bool { licenseOk && envOk && gameOk }
    }

    func runPreflight(completion: @escaping (PreflightResult) -> Void) {
        var result = PreflightResult()

        // 1. License check — re-validate key
        guard !sessionKey.isEmpty else {
            result.licenseDetail = "Sin sesión activa"
            completion(result)
            return
        }

        KeyValidator.validate(key: sessionKey) { [weak self] success, message, remaining, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                result.licenseOk = success && remaining > 0
                result.licenseDetail = result.licenseOk ? "Clave vigente" : (message ?? "Key expirada")
                if result.licenseOk {
                    self.remainingSeconds = remaining
                }

                // 2. Environment check — ¿se puede intentar inyectar?
                // En iOS 27+ la detección por enumeración es poco fiable, así que
                // se acepta el canal AirLift como entorno válido.
                result.envOk = InjectorService.canAttemptInjection(for: self.selectedGame)
                result.envDetail = result.envOk
                    ? "\(self.selectedGame == .freeFireMax ? "Free Fire MAX" : "Free Fire") listo"
                    : "Juego no instalado"

                // 3. Game status — always allow injection
                result.gameOk = true
                result.gameDetail = "Listo para inyectar"

                completion(result)
            }
        }
    }

    // MARK: - Inject

    func inject(completion: @escaping (Bool, String) -> Void) {
        guard !operationInFlight else {
            completion(false, "Ya hay una operación en curso.")
            return
        }
        guard !sessionKey.isEmpty else {
            completion(false, "Sesión no autorizada.")
            return
        }
        guard let mode = selectedMode ?? DavizinModeCatalog.enabledModes(for: selectedGame).first else {
            completion(false, "No hay un modo disponible en el Worker.")
            return
        }

        // Candado de inyección anti-crackeo (acotado, NO mira jailbreak).
        // Si alguien está instrumentando el proceso en caliente (debugger /
        // Frida / DYLD_INSERT) para quitar el check de key, degradamos con un
        // error genérico que no delata qué lo disparó.
        guard !NyxelAntiTamper.inspectForInjection().isSuspect else {
            operationState = .failed("No se pudo iniciar la operación.")
            completion(false, "No se pudo iniciar la operación.")
            return
        }

        operationInFlight = true
        operationState = .injecting

        // Revalidar SIEMPRE la key contra el servidor justo antes de inyectar.
        // Evita que una key ya vencida/revocada/pausada siga inyectando sólo
        // por tener la app abierta o en segundo plano. Un fallo de red también
        // bloquea la inyección (sin cerrar sesión): sin servidor no se inyecta.
        KeyValidator.validate(key: sessionKey) { [weak self] vOk, vMsg, vRemaining, _ in
            DispatchQueue.main.async {
                guard let self else { return }
                let approved = (KeyValidator.lastUdidStatus == "approved")
                if KeyValidator.maintenanceOn || !vOk || vRemaining <= 0 || !approved {
                    self.operationInFlight = false
                    let m: String
                    if KeyValidator.maintenanceOn {
                        m = KeyValidator.maintenanceMessage.isEmpty
                            ? "Nyxel está en mantenimiento. Tu tiempo no corre."
                            : KeyValidator.maintenanceMessage
                    } else if !approved {
                        m = "Tu dispositivo ya no está aprobado por tu vendedor."
                    } else {
                        m = (vMsg.isEmpty ? "Tu key ya no es válida o se agotó." : vMsg)
                    }
                    self.operationState = .failed(m)
                    completion(false, m)
                    return
                }
                self.remainingSeconds = vRemaining

                self.authenticateForInjection { [weak self] allowed in
            guard let self else { return }
            guard allowed else {
                self.operationInFlight = false
                self.operationState = .failed("Autenticación cancelada.")
                completion(false, "Autenticación cancelada.")
                return
            }

            let game = self.selectedGame
            let key = self.sessionKey
            let hwid = self.sessionHWID

            let v = NyxelDeviceInfo.versionTuple
            let needsAirLift = NyxelSupportPolicy.requiresPairingTunnel(major: v.major, minor: v.minor, patch: v.patch, build: NyxelSupportPolicy.currentBuild)
            let method = needsAirLift ? "AirLift" : "MCM"
            NyxelActivityLog.record("V2Bridge: inyeccion iniciada game=\(game.rawValue) mode=\(mode.id) iOS=\(NyxelDeviceInfo.osVersion) método=\(method)")
            NyxelLogStore.shared.append(.info, "Inyección · modo=\(mode.id) · juego=\(game.rawValue) · \(method)")

            let holoId = self.selectedHoloId
            NyxelLogStore.shared.append(.info,
                "Bridge inject · modo=\(mode.id) · holo='\(holoId)'")

            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                let modeResult = InjectorService.inject(game: game, mode: mode, key: key, hwid: hwid)
                DispatchQueue.main.async {
                    guard let self else { return }
                    if !modeResult.success {
                        self.operationInFlight = false
                        self.operationState = .failed(modeResult.message)
                        NyxelActivityLog.record("V2Bridge: modo falló — \(modeResult.message)")
                        NyxelLogStore.shared.append(.error, "Inyección FAIL · \(modeResult.message)")
                        completion(false, modeResult.message)
                        return
                    }
                    NyxelActivityLog.record("V2Bridge: modo OK — \(mode.id) vía \(method)")
                    NyxelLogStore.shared.append(.info, "Inyección OK · \(mode.id) · \(method)")

                    // Si hay holograma seleccionado, lo encadenamos como un
                    // segundo pase usando el mismo pipeline (worse_query +
                    // bad_query). Si no hay, terminamos aquí.
                    guard !holoId.isEmpty else {
                        self.operationInFlight = false
                        self.operationState = .succeeded(modeResult.message)
                        self.isInjected = true
                        NyxelInjectCounter.shared.bump()
                        NyxelCleanupFlow.markInjectionSucceeded(for: game)
                        completion(true, modeResult.message)
                        return
                    }

                    let holoBaseId = holoId.hasSuffix("-ff") ? String(holoId.dropLast(3)) : holoId
                    let holoFile = KeyValidator.cachedFiles.first { ($0.id ?? "") == holoBaseId || ($0.id ?? "") == holoBaseId + "-ff" }
                    if let holoFile, !KeyValidator.canAccessHologram(holoFile) {
                        NyxelLogStore.shared.append(.warn, "Holo · tier \(KeyValidator.currentTier) no tiene acceso a \(holoBaseId)")
                        self.operationInFlight = false
                        self.operationState = .succeeded(modeResult.message)
                        self.isInjected = true
                        NyxelInjectCounter.shared.bump()
                        NyxelCleanupFlow.markInjectionSucceeded(for: game)
                        completion(true, modeResult.message)
                        return
                    }
                    let ffEntry = KeyValidator.cachedFiles.first { f in
                        f.id == (holoBaseId + "-ff")
                    }
                    let maxEntry = KeyValidator.cachedFiles.first { f in
                        f.id == holoBaseId
                    }
                    let slotFF = ffEntry?.slots?.ff?.replaces ?? ffEntry?.replaces
                    let slotMax = maxEntry?.slots?.ffmax?.replaces ?? maxEntry?.replaces
                    let holoMode = DavizinMode(
                        id: holoBaseId,
                        label: "Holograma \(holoBaseId)",
                        enabled: true,
                        pathMax: slotMax,
                        pathNormal: slotFF
                    )
                    NyxelLogStore.shared.append(.info,
                        "Holo · inyectando \(holoBaseId) → ff='\(slotFF ?? "nil")' ffmax='\(slotMax ?? "nil")'")
                    NyxelActivityLog.record("V2Bridge: encadenando holo=\(holoBaseId) ff=\(slotFF ?? "nil") ffmax=\(slotMax ?? "nil")")

                    // Snapshot del estado del MODO en UserDefaults — el inject
                    // del holo escribe en sus propias UserDefaults keys per-game
                    // (activePathKey, originalMissingKey, restoreCompletedKey,
                    // restoreDigestKey) y las sobrescribe. Si no restauramos,
                    // LIMPIAR busca el respaldo del holo en vez del modo y falla
                    // con 'No se encontró el respaldo original'.
                    let activePK = (game == .freeFireMax ? "dz_active_path_max" : "dz_active_path_normal")
                    let origMissPK = (game == .freeFireMax ? "dz_original_missing_max" : "dz_original_missing_normal")
                    let restCompletedPK = (game == .freeFireMax ? "dz_restore_completed_max" : "dz_restore_completed_normal")
                    let restDigestPK = (game == .freeFireMax ? "dz_restore_digest_max" : "dz_restore_digest_normal")
                    let ud = UserDefaults.standard
                    let saved_activePath = ud.string(forKey: activePK)
                    let saved_origMiss = ud.bool(forKey: origMissPK)
                    let saved_restCompleted = ud.bool(forKey: restCompletedPK)
                    let saved_restDigest = ud.string(forKey: restDigestPK)

                    DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                        let holoResult = InjectorService.inject(game: game, mode: holoMode, key: key, hwid: hwid)
                        // Restauramos el estado del modo para que LIMPIAR siga
                        // el track del modo (pecho/cuello/…), no del holo.
                        if let v = saved_activePath { ud.set(v, forKey: activePK) } else { ud.removeObject(forKey: activePK) }
                        ud.set(saved_origMiss, forKey: origMissPK)
                        ud.set(saved_restCompleted, forKey: restCompletedPK)
                        if let v = saved_restDigest { ud.set(v, forKey: restDigestPK) } else { ud.removeObject(forKey: restDigestPK) }
                        DispatchQueue.main.async {
                            guard let self else { return }
                            self.operationInFlight = false
                            if holoResult.success {
                                self.operationState = .succeeded(modeResult.message)
                                self.isInjected = true
                                NyxelInjectCounter.shared.bump()
                                NyxelCleanupFlow.markInjectionSucceeded(for: game)
                                NyxelLogStore.shared.append(.info, "Holo OK · \(holoId)")
                                completion(true, "\(modeResult.message) · holograma vinculado")
                            } else {
                                // El modo ya se inyectó bien, solo falló el holo.
                                self.operationState = .succeeded(modeResult.message)
                                self.isInjected = true
                                NyxelInjectCounter.shared.bump()
                                NyxelCleanupFlow.markInjectionSucceeded(for: game)
                                NyxelLogStore.shared.append(.warn, "Holo FAIL · \(holoResult.message)")
                                completion(true, "\(modeResult.message) (holograma no vinculado: \(holoResult.message))")
                            }
                        }
                    }
                }
            }
        }
            }
        }
    }

    // MARK: - Clean / Uninject

    func clean(completion: @escaping (Bool, String) -> Void) {
        guard !operationInFlight else {
            completion(false, "Ya hay una operación en curso.")
            return
        }

        operationInFlight = true
        operationState = .cleaning
        let game = selectedGame

        NyxelActivityLog.record("V2Bridge: limpieza iniciada game=\(game.rawValue)")

        let runClean = { [weak self] in
            DispatchQueue.global(qos: .userInitiated).async {
                let result = InjectorService.uninject(game: game)
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.operationInFlight = false
                    if result.success {
                        self.operationState = .succeeded(result.message)
                        self.isInjected = false
                        NyxelCleanupFlow.markCleaningSucceeded(for: game)
                    } else {
                        self.operationState = .failed(result.message)
                    }
                    completion(result.success, result.message)
                }
            }
        }

        runClean()
    }

    // MARK: - Auth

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

    // MARK: - Countdown

    private func startCountdown() {
        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            if self.remainingSeconds > 0 {
                self.remainingSeconds -= 1
            }
        }
    }

    var countdownString: String {
        let d = remainingSeconds / 86400
        let h = (remainingSeconds % 86400) / 3600
        let m = (remainingSeconds % 3600) / 60
        let s = remainingSeconds % 60
        if d > 0 { return String(format: "%dd %02dh %02dm", d, h, m) }
        return String(format: "%02d:%02d:%02d", h, m, s)
    }

    // MARK: - Game selection

    func setGame(_ game: DavizinGame) {
        selectedGame = game
        UserDefaults.standard.set(game.rawValue, forKey: "dz_last_game")
        selectedMode = nil
        modesVersion += 1
    }

    func setMode(_ mode: DavizinMode) {
        selectedMode = mode
        UserDefaults.standard.set(mode.rawValue, forKey: "dz_last_mode")
    }
}

// MARK: - Operation state for V2

enum NyxelV2OperationState: Equatable {
    case idle
    case checking
    case injecting
    case cleaning
    case succeeded(String)
    case failed(String)

    static func == (lhs: Self, rhs: Self) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle), (.checking, .checking),
             (.injecting, .injecting), (.cleaning, .cleaning):
            return true
        case (.succeeded(let a), .succeeded(let b)):
            return a == b
        case (.failed(let a), .failed(let b)):
            return a == b
        default:
            return false
        }
    }
}
