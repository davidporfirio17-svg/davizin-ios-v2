import Foundation
import UIKit
import Security
import CryptoKit

struct KeyResponse: Codable {
    let success: Bool
    let message: String?
    let error_code: String?
    let remaining_seconds: Int?
    let data: KeyData?
    let signature: String?
    let ed25519: String?
    let notice: String?
}

enum NyxelResponseVerifier {
    private static let pubKey: Curve25519.Signing.PublicKey? = {
        guard let raw = Data(base64Encoded: NyxelStringShield.ed25519PublicKeyB64) else { return nil }
        return try? Curve25519.Signing.PublicKey(rawRepresentation: raw)
    }()

    /// Verifica que el Worker firmó legítimamente la respuesta. Material
    /// firmado: "key|rem|expire" en UTF-8. Devuelve true si no hay firma
    /// (compat durante rollout del server); rechaza explícitamente una firma
    /// malformada o inválida.
    static func verify(response: KeyResponse, forKey key: String) -> Bool {
        guard let sigB64 = response.ed25519, !sigB64.isEmpty else { return true }
        guard let sig = Data(base64Encoded: sigB64),
              let pub = pubKey else { return false }
        let rem = response.data?.remaining_seconds ?? response.remaining_seconds ?? 0
        let expire = response.data?.expire ?? 0
        let material = "\(key)|\(rem)|\(expire)".data(using: .utf8) ?? Data()
        return pub.isValidSignature(sig, for: material)
    }
}

struct KeyData: Codable {
    let container_access_ready: Bool?
    let remaining_seconds: Int?
    let expire: Int64?
    let token: String?
    let resource_key: String?
    let tier: String?
    let modes: [DavizinMode]?
    let client_session: String?
    let country: String?
}

class KeyValidator {

    /// Token efímero emitido por el Worker para las operaciones posteriores.
    /// No se persiste en UserDefaults: debe desaparecer al cerrar la app.
    private(set) static var currentSessionToken: String?
    private(set) static var lastCountryCode: String?
    private(set) static var lastValidationWasVersionUnavailable = false

    static func clearSession() {
        currentSessionToken = nil
        lastCountryCode = nil
        lastValidationWasVersionUnavailable = false
    }

    private static let installationService = "com.davizin.client-installation"

    /// Identificador aleatorio por instalación, protegido por Keychain y no incluido en backups.
    static func getInstallationID() -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: installationService,
            kSecAttrAccount as String: "installation-id",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        if SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
           let data = result as? Data,
           let value = String(data: data, encoding: .utf8),
           !value.isEmpty {
            return value
        }

        let value = UUID().uuidString.lowercased()
        let add: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: installationService,
            kSecAttrAccount as String: "installation-id",
            kSecValueData as String: Data(value.utf8),
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]
        SecItemAdd(add as CFDictionary, nil)
        return value
    }

    static func getAppBuild() -> String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
    }

    /// Añade identidad de instalación, build y sesión a cada solicitud sensible.
    static func applySecurityHeaders(to request: inout URLRequest) {
        request.setValue(getInstallationID(), forHTTPHeaderField: "X-DZ-Installation")
        request.setValue(getAppBuild(), forHTTPHeaderField: "X-DZ-Build")
        if let session = currentSessionToken, !session.isEmpty {
            request.setValue(session, forHTTPHeaderField: "X-DZ-Session")
        }
        // Telemetria pasiva del runtime guard. El servidor puede usar esto
        // para correlacionar entornos hostiles con keys y decidir bloquear.
        // Al cliente no le cuesta nada y no cambia el flujo normal.
        // Re-chequear ANTES de mandar la telemetria. Atrapa Frida attach
        // posterior al launch.
        NyxelRuntimeGuard.recheck()
        var envFlags: [String] = []
        if NyxelRuntimeGuard.isJailbroken { envFlags.append("jb") }
        if NyxelRuntimeGuard.hookingSuspected { envFlags.append("hook") }
        if !envFlags.isEmpty {
            request.setValue(envFlags.joined(separator: ","), forHTTPHeaderField: "X-DZ-Env")
        }
        // Hash del ejecutable local. El servidor puede comparar contra el
        // hash canonico del binario que publicaste y detectar parches.
        if let binHash = NyxelRuntimeGuard.binaryHashHex() {
            request.setValue(binHash, forHTTPHeaderField: "X-DZ-Bin")
        }
    }

    static func getDeviceHWID() -> String {
        if let hwid = UIDevice.current.identifierForVendor?.uuidString {
            return hwid
        }
        return UUID().uuidString
    }

    static func getDeviceModel() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let model = String(bytes: Data(bytes: &systemInfo.machine, count: Int(_SYS_NAMELEN)), encoding: .ascii)?.trimmingCharacters(in: .controlCharacters) ?? "Unknown"
        return model
    }

    static func getIOSVersion() -> String {
        return UIDevice.current.systemVersion
    }

    static func validate(key: String, completion: @escaping (Bool, String, Int, String?) -> Void) {
        validateWithSeconds(key: key, completion: completion)
    }

    static func fetchHoloModes(key: String, completion: @escaping (Bool) -> Void) {
        fetchHoloModes(key: key, attempt: 1, completion: completion)
    }

    private static func fetchHoloModes(key: String, attempt: Int, completion: @escaping (Bool) -> Void) {
        // Host + path se descifran del shield; no quedan strings en el binario.
        guard let url = NyxelStringShield.workerURL(NyxelStringShield.workerHostDZ, path: NyxelStringShield.pathHoloModes) else {
            NyxelActivityLog.record("HoloModes: URL inválida")
            completion(false)
            return
        }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 15
        request.setValue(key.uppercased(), forHTTPHeaderField: NyxelStringShield.headerKey)
        request.setValue(getDeviceHWID(), forHTTPHeaderField: NyxelStringShield.headerHWID)
        applySecurityHeaders(to: &request)

        // No loguear la URL completa al ActivityLog para evitar que acabe en los
        // logs que el usuario comparte (ya pasó antes con /holo-modes).
        NyxelActivityLog.record("HoloModes fetch intento=\(attempt)")

        URLSession(configuration: .ephemeral).dataTask(with: request) { data, response, error in
            let http = (response as? HTTPURLResponse)?.statusCode ?? -1
            let bodySnippet: String = {
                guard let data = data, !data.isEmpty else { return "<sin cuerpo>" }
                let s = String(data: data.prefix(240), encoding: .utf8) ?? "<no utf8>"
                return s.replacingOccurrences(of: "\n", with: " ")
            }()
            NyxelActivityLog.record("HoloModes HTTP=\(http) bytes=\(data?.count ?? 0) attempt=\(attempt)")

            DispatchQueue.main.async {
                if let error = error {
                    NyxelActivityLog.record("HoloModes error de red: \(error.localizedDescription)")
                    // Reintento una vez tras 2s en caso de error de red.
                    if attempt < 2 {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            fetchHoloModes(key: key, attempt: attempt + 1, completion: completion)
                        }
                        return
                    }
                    completion(false)
                    return
                }
                guard http == 200, let data = data else {
                    NyxelActivityLog.record("HoloModes respuesta no OK — http=\(http) body=\(bodySnippet)")
                    if attempt < 2 {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            fetchHoloModes(key: key, attempt: attempt + 1, completion: completion)
                        }
                        return
                    }
                    completion(false)
                    return
                }
                struct HoloResponse: Codable {
                    let success: Bool
                    let modes: [DavizinMode]?
                    let error: String?
                }
                guard let resp = try? JSONDecoder().decode(HoloResponse.self, from: data) else {
                    NyxelActivityLog.record("HoloModes JSON inválido — body=\(bodySnippet)")
                    completion(false)
                    return
                }
                guard resp.success, let modes = resp.modes else {
                    NyxelActivityLog.record("HoloModes success=false o modes nulos — error=\(resp.error ?? "nil") body=\(bodySnippet)")
                    completion(false)
                    return
                }
                DavizinModeCatalog.saveHoloModes(modes)
                NyxelActivityLog.record("HoloModes OK — \(modes.count) hologramas")
                completion(true)
            }
        }.resume()
    }

    static func validateWithSeconds(key: String, completion: @escaping (Bool, String, Int, String?) -> Void) {
        // Check system compatibility before attempting key validation
        guard NyxelOperationGuard.canProceedWithKeyValidation() else {
            let errorMsg = "Sistema no soportado: \(NyxelSupportPolicy.currentSystemDescription)"
            nyxelLog("Key validation blocked: \(errorMsg)", level: "WARN")
            NyxelRemoteConfigStore.recordFailure("\(NyxelErrorCode.unsupportedSystem) — \(errorMsg)")
            completion(false, errorMsg, 0, nil)
            return
        }
        
        guard let url = NyxelStringShield.workerURL(NyxelStringShield.workerHostDZ, path: NyxelStringShield.pathCheck) else {
            completion(false, "URL inválida", 0, nil)
            return
        }

			var request = URLRequest(url: url)
			request.httpMethod = "POST"
			request.cachePolicy = .reloadIgnoringLocalCacheData
			request.setValue("application/json", forHTTPHeaderField: "Content-Type")
			request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
			request.timeoutInterval = 15
        applySecurityHeaders(to: &request)

        let hwid = getDeviceHWID()
        let model = getDeviceModel()
        let ios = getIOSVersion()
        let upperKey = key.uppercased()
        let appVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        let appBuild = getAppBuild()

        let body: [String: Any] = [
            "key": upperKey,
            "username": upperKey,
            "hwid": hwid,
            "model": model,
            "ios": ios,
            "app_version": appVersion,
            "app_build": appBuild,
            "installation_id": getInstallationID()
        ]

        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        NyxelActivityLog.record("KeyValidator enviando validación — build=\(appBuild), version=\(appVersion)")

        URLSession(configuration: .ephemeral).dataTask(with: request) { data, response, error in
            DispatchQueue.main.async {
                let httpStatus = (response as? HTTPURLResponse)?.statusCode ?? -1
                NyxelActivityLog.record("KeyValidator respuesta HTTP \(httpStatus)")

                if let error = error {
                    NyxelActivityLog.record("KeyValidator error de red: \(error.localizedDescription)")
                    NyxelRemoteConfigStore.recordFailure("\(NyxelErrorCode.workerUnavailable) — \(error.localizedDescription)")
                    completion(false, "Error de conexión: \(error.localizedDescription)", 0, nil)
                    return
                }

                guard let data = data else {
                    NyxelActivityLog.record("KeyValidator sin datos en respuesta")
                    NyxelRemoteConfigStore.recordFailure("\(NyxelErrorCode.workerUnavailable) — Sin respuesta")
                    completion(false, "Sin respuesta del servidor", 0, nil)
                    return
                }

                do {
                    let resp = try JSONDecoder().decode(KeyResponse.self, from: data)
                    lastCountryCode = resp.data?.country?.uppercased()
                    lastValidationWasVersionUnavailable = resp.error_code == "VERSION_UNAVAILABLE"
                    let rem = resp.data?.remaining_seconds ?? resp.remaining_seconds ?? 0

                    if resp.success {
                        // Firma ed25519: si está presente debe verificar. Esto
                        // bloquea un Worker suplantado (MITM, DNS rebind, fake
                        // server) que devuelva éxito con modos manipulados.
                        guard NyxelResponseVerifier.verify(response: resp, forKey: key) else {
                            NyxelActivityLog.record("KeyValidator firma ed25519 inválida — respuesta rechazada")
                            NyxelRemoteConfigStore.recordFailure("\(NyxelErrorCode.workerUnavailable) — Firma inválida")
                            completion(false, "Respuesta no autorizada. Reinicia la app.", 0, nil)
                            return
                        }
                        let modes = resp.data?.modes ?? []
                        guard modes.count <= 64 else {
                            NyxelRemoteConfigStore.recordFailure("\(NyxelErrorCode.invalidConfiguration) — Demasiados modos")
                            completion(false, "Configuración inválida. Inténtalo más tarde.", 0, nil)
                            return
                        }
                        DavizinModeCatalog.save(modes)
                        guard let session = resp.data?.client_session, !session.isEmpty else {
                            NyxelRemoteConfigStore.recordFailure("\(NyxelErrorCode.invalidConfiguration) — Sesión ausente")
                            completion(false, "Respuesta incompleta. Servidor no autorizado.", 0, nil)
                            return
                        }
                        currentSessionToken = session
                        NyxelRemoteConfigStore.recordAccepted()
                        NyxelActivityLog.record("KeyValidator login exitoso — \(modes.count) modos, \(rem) seg restantes")
                    } else {
                        currentSessionToken = nil
                        NyxelActivityLog.record("KeyValidator login rechazado — error_code=\(resp.error_code ?? "(nil)"), message=\(resp.message ?? "(nil)")")
                    }

                    completion(resp.success, resp.message ?? "ok", rem, resp.notice)
                } catch {
                    NyxelActivityLog.record("KeyValidator JSON decode error: \(error)")
                    lastValidationWasVersionUnavailable = false
                    NyxelRemoteConfigStore.recordFailure("\(NyxelErrorCode.invalidConfiguration) — Respuesta no válida")
                    completion(false, "Error al procesar respuesta del servidor", 0, nil)
                }
            }
        }.resume()
    }
}
