import Foundation
import CryptoKit

struct InjectorResult {
    let success: Bool
    let message: String
}

// MARK: - Injection diagnostics (log only)
fileprivate func sendErrorNotification(_ title: String, _ body: String) {
    NyxelActivityLog.record("\(title): \(body)")
}

private final class MCMContainerLookupResult {
    private let lock = NSLock()
    private var storedPath: String?
    private var storedError: String?

    func store(path: String?, error: String?) {
        lock.lock()
        storedPath = path
        storedError = error
        lock.unlock()
    }

    func snapshot() -> (path: String?, error: String?) {
        lock.lock()
        defer { lock.unlock() }
        return (storedPath, storedError)
    }
}

// Carpeta base donde vive el archivo dentro del contenedor de Free Fire.
private let kBaseFolder = "Documents/contentcache/Compulsory/ios/gameassetbundles/avatar"
// Host + path se componen en memoria desde NyxelStringShield (no está en el binario como string plano).
private var kConfigURL: String { "https://\(NyxelStringShield.workerHostDZ)\(NyxelStringShield.pathAppConfig)" }

// Valores originales: se conservan como respaldo si el Worker no responde.
private func defaultDestFileName(for game: DavizinGame) -> String {
    switch game {
    case .freeFireMax:
        return "assetindexer.PENojQAQf9a1l6Dzjs0n1Z3rtVU~3D"
    case .freeFire:
        return "assetindexer.H5ak1JM1Eck~2FxRcJrEp~2FMzeuqmY~3D"
    }
}

private func isSafeAssetFileName(_ value: String) -> Bool {
    guard value.hasPrefix("assetindexer."), value.count <= 180 else { return false }
    let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._~-=")
    return !value.isEmpty && value.unicodeScalars.allSatisfy { allowed.contains($0) }
}

private func savedDestFileName(for game: DavizinGame) -> String {
    let key = game == .freeFireMax ? "dz_active_dest_max" : "dz_active_dest_normal"
    if let saved = UserDefaults.standard.string(forKey: key), isSafeAssetFileName(saved) { return saved }
    return defaultDestFileName(for: game)
}

private func isSafeRelativePath(_ value: String) -> Bool {
    guard value.hasPrefix("Documents/"), value.count <= 240, !value.contains(".."), !value.contains("//") else { return false }
    let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789._~/-=")
    return value.unicodeScalars.allSatisfy { allowed.contains($0) }
}

private func destPathRel(for game: DavizinGame, mode: DavizinMode) -> String {
    let configured = game == .freeFireMax ? mode.pathMax : mode.pathNormal
    if let configured, isSafeRelativePath(configured) { return configured }
    return kBaseFolder + "/" + savedDestFileName(for: game)
}

private func activePathKey(for game: DavizinGame) -> String {
    return game == .freeFireMax ? "dz_active_path_max" : "dz_active_path_normal"
}

private func activePathsKey(for game: DavizinGame) -> String {
    game == .freeFireMax ? "dz_active_paths_max" : "dz_active_paths_normal"
}

private func storedActivePaths(for game: DavizinGame) -> [String] {
    if let arr = UserDefaults.standard.stringArray(forKey: activePathsKey(for: game)), !arr.isEmpty {
        return arr.filter { isSafeRelativePath($0) }
    }
    if let single = UserDefaults.standard.string(forKey: activePathKey(for: game)), isSafeRelativePath(single) {
        return [single]
    }
    return []
}

private func appendActivePath(_ path: String, for game: DavizinGame) {
    var paths = storedActivePaths(for: game)
    if !paths.contains(path) { paths.append(path) }
    UserDefaults.standard.set(paths, forKey: activePathsKey(for: game))
    UserDefaults.standard.set(path, forKey: activePathKey(for: game))
}

private func clearAllActivePaths(for game: DavizinGame) {
    UserDefaults.standard.removeObject(forKey: activePathsKey(for: game))
    UserDefaults.standard.removeObject(forKey: activePathKey(for: game))
}

private func setStoredActivePaths(_ paths: [String], for game: DavizinGame) {
    let safe = paths.filter { isSafeRelativePath($0) }
    if safe.isEmpty {
        clearAllActivePaths(for: game)
    } else {
        UserDefaults.standard.set(safe, forKey: activePathsKey(for: game))
        if let last = safe.last {
            UserDefaults.standard.set(last, forKey: activePathKey(for: game))
        }
    }
}

private func removeActivePath(_ path: String, for game: DavizinGame) {
    var paths = storedActivePaths(for: game)
    paths.removeAll { $0 == path }
    if paths.isEmpty {
        clearAllActivePaths(for: game)
    } else {
        UserDefaults.standard.set(paths, forKey: activePathsKey(for: game))
        if let last = paths.last {
            UserDefaults.standard.set(last, forKey: activePathKey(for: game))
        }
    }
}

private func originalMissingKey(for game: DavizinGame) -> String {
    return game == .freeFireMax ? "dz_original_missing_max" : "dz_original_missing_normal"
}

private func restoreCompletedKey(for game: DavizinGame) -> String {
    return game == .freeFireMax ? "dz_restore_completed_max" : "dz_restore_completed_normal"
}

private func restoreDigestKey(for game: DavizinGame) -> String {
    return game == .freeFireMax ? "dz_restore_digest_max" : "dz_restore_digest_normal"
}

private func legacyDestPathRel(for game: DavizinGame) -> String {
    return kBaseFolder + "/" + savedDestFileName(for: game)
}

private func backPathRel(for game: DavizinGame, mode: DavizinMode) -> String {
    return disguisedBackupPath(for: destPathRel(for: game, mode: mode))
}

/// Nombre de respaldo disfrazado: antes era "<archivo>.original", que se ve
/// obvio en Filza/cualquier explorador de archivos (delata que algo se tocó).
/// Ahora se genera un nombre determinista con el mismo patron visual que un
/// asset real de Unity ("assetindexer.<hash>"), sin extension rara, y vive
/// en la misma carpeta — se mezcla con los demas archivos de assets reales.
private func disguisedBackupPath(for relPath: String) -> String {
    let folder = (relPath as NSString).deletingLastPathComponent
    let digest = SHA256.hash(data: Data(relPath.utf8))
    let hex = digest.compactMap { String(format: "%02x", $0) }.joined()
    let disguisedName = "assetindexer." + String(hex.prefix(28))
    return folder.isEmpty ? disguisedName : folder + "/" + disguisedName
}

private func localRestoreBackupURL(for game: DavizinGame, relativePath: String) throws -> URL {
    let fileManager = FileManager.default
    let appSupport = try fileManager.url(
        for: .applicationSupportDirectory,
        in: .userDomainMask,
        appropriateFor: nil,
        create: true
    )
    let backupDirectory = appSupport.appendingPathComponent("NyxelRestoreBackups", isDirectory: true)
    try fileManager.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
    let identity = Data("\(String(describing: game))|\(relativePath)".utf8)
    let digest = SHA256.hash(data: identity).map { String(format: "%02x", $0) }.joined()
    return backupDirectory.appendingPathComponent("original-\(digest).bin")
}

private func saveLocalRestoreBackup(_ data: Data, to url: URL) throws {
    try data.write(to: url, options: .atomic)
    try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
}

private func restoreDigest(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

private func requiresPairingTransportOnCurrentDevice() -> Bool {
    let device = NyxelDeviceInfo.versionTuple
    return NyxelSupportPolicy.requiresPairingTunnel(
        major: device.major,
        minor: device.minor,
        patch: device.patch,
        build: NyxelSupportPolicy.currentBuild
    )
}

// Base del Worker que sirve los cache_res desde KV. Se arma del shield en runtime.
private var kCacheBaseURL: String { "https://\(NyxelStringShield.workerHostDZ)" }

class InjectorService {
    private static let kAirLiftFailedKey = "dz_airlift_failed_session"
    private static var airLiftFailedOnce: Bool {
        get { UserDefaults.standard.bool(forKey: kAirLiftFailedKey) }
        set { UserDefaults.standard.set(newValue, forKey: kAirLiftFailedKey) }
    }

    // Cache del container path para que inyecciones sucesivas no esperen MCM/Discovery.
    private static func cachedContainerPath(for bundleID: String) -> String? {
        guard let path = UserDefaults.standard.string(forKey: "dz_cached_container_" + bundleID),
              !path.isEmpty,
              FileManager.default.fileExists(atPath: path) else { return nil }
        return path
    }
    private static func cacheContainerPath(_ path: String, for bundleID: String) {
        UserDefaults.standard.set(path, forKey: "dz_cached_container_" + bundleID)
    }

    // Último recurso: pedir el container por AirLift InstProxy (requiere pairing guardado).
    private static func resolveContainerViaAirLift(bundleID: String) -> String? {
        guard let record = NixelPairingRecordStore.shared.load(deviceID: "2424") else { return nil }
        let pairingURL = FileManager.default.temporaryDirectory.appendingPathComponent("nyxel-container-resolve-\(UUID().uuidString).plist")
        do {
            try record.write(to: pairingURL, options: .atomic)
            defer { try? FileManager.default.removeItem(at: pairingURL) }
            var containerPointer: UnsafeMutablePointer<CChar>?
            var errorPointer: UnsafeMutablePointer<CChar>?
            let code = pairingURL.path.withCString { pairing in
                bundleID.withCString { bundle in
                    al_find_app_container(pairing, bundle, { _, _ in }, nil, &containerPointer, &errorPointer)
                }
            }
            defer {
                if let containerPointer { al_string_free(containerPointer) }
                if let errorPointer { al_string_free(errorPointer) }
            }
            guard code == 0, let containerPointer else { return nil }
            let path = String(cString: containerPointer)
            guard path.hasPrefix("/var/mobile/Containers/Data/Application/") ||
                  path.hasPrefix("/private/var/mobile/Containers/Data/Application/") else { return nil }
            return path
        } catch {
            return nil
        }
    }

    static func isModeAlreadyInjected(game: DavizinGame, mode: DavizinMode) -> Bool {
        let path = destPathRel(for: game, mode: mode)
        return storedActivePaths(for: game).contains(path)
    }

    static func activeInjectionCount(for game: DavizinGame) -> Int {
        storedActivePaths(for: game).count
    }

    private static let mcmLookupQueue = DispatchQueue(label: "com.davizin.mcm-container-lookup", qos: .userInitiated)

    private static func bundleID(for game: DavizinGame) -> String {
        game.bundleID
    }

    private static func getContainerPathWithTimeout(bundleID: String, timeout: TimeInterval, error: inout String?) -> String? {
        let completed = DispatchSemaphore(value: 0)
        let result = MCMContainerLookupResult()
        mcmLookupQueue.async {
            var lookupError: NSString?
            let path = DavizinGetContainerPath(bundleID, &lookupError)
            result.store(path: path as String?, error: lookupError as String?)
            completed.signal()
        }

        guard completed.wait(timeout: .now() + timeout) == .success else {
            error = "MCM container lookup timed out after \(Int(timeout)) seconds"
            NyxelActivityLog.record("PASO 3: MCM timeout tras \(Int(timeout))s; se cancela antes de inyectar")
            return nil
        }
        let value = result.snapshot()
        error = value.error
        return value.path
    }

    /// Escribe en el contenedor del juego. Si hay un registro de pairing
    /// AirLift guardado, usa ese canal (permisos elevados vía house_arrest/AFC);
    /// si no, cae al acceso directo de siempre. `relPath` es relativo al
    /// contenedor (p. ej. "Documents/.../avatar/assetindexer.xxx").
    private struct ContainerWriteError: LocalizedError {
        let airliftNote: String
        let directError: Swift.Error
        var errorDescription: String? { "\(directError.localizedDescription) [\(airliftNote)]" }
    }

    private static func writeToContainer(_ data: Data, relPath: String, container: String, bundleID: String) -> Swift.Error? {
        let fullPath = container + "/" + relPath
        let parentDir = (fullPath as NSString).deletingLastPathComponent

        let pairingRequired = requiresPairingTransportOnCurrentDevice()

        NyxelActivityLog.record("DIAG writeToContainer relPath=\(relPath) pairingRequired=\(pairingRequired) airLiftAvailable=\(NixelAirLiftFileChannel.isAvailable)")

        // --- iOS 27+: Probe sin VPN PRIMERO, luego AirLift como fallback ---
        if pairingRequired {
            // ── PASO A: Probe de sandbox escape sin VPN ──
            if !container.isEmpty {
                NyxelActivityLog.record("DIAG iOS 27+ probe sin VPN para \(relPath) container=\(container)")
                var probeResult = DavizinProbeContainerWriteAccess(container, bundleID)
                let probeDetail = withUnsafePointer(to: &probeResult.detail) { ptr in
                    String(cString: UnsafeRawPointer(ptr).assumingMemoryBound(to: CChar.self))
                }
                let probeDiag = String(cString: DavizinLastProbeDiagnostic())
                NyxelActivityLog.record("DIAG probe resultado: method=\(probeResult.method) writeOK=\(probeResult.writeOK) detail=\(probeDetail)")
                NyxelActivityLog.record("DIAG probe diagnostics: \(probeDiag)")

                if probeResult.writeOK {
                    NyxelActivityLog.record("DIAG probe EXITOSO method=\(probeResult.method) — escribiendo directo sin VPN")
                    try? FileManager.default.createDirectory(atPath: parentDir, withIntermediateDirectories: true)
                    let url = URL(fileURLWithPath: fullPath)
                    do {
                        try data.write(to: url, options: [])
                        // VERIFICACIÓN: confirmar que el archivo aterrizó
                        if FileManager.default.fileExists(atPath: fullPath),
                           let attrs = try? FileManager.default.attributesOfItem(atPath: fullPath),
                           let size = attrs[.size] as? Int, size == data.count {
                            NyxelActivityLog.record("DIAG iOS 27+ probe write VERIFIED OK bytes=\(data.count) method=\(probeResult.method)")
                            return nil
                        }
                        NyxelActivityLog.record("DIAG iOS 27+ probe write returned OK but VERIFICATION FAILED — file missing or size mismatch")
                    } catch {
                        NyxelActivityLog.record("DIAG iOS 27+ probe write threw: \(error.localizedDescription)")
                    }
                    // Intento atómico como fallback
                    do {
                        try data.write(to: url, options: .atomic)
                        if FileManager.default.fileExists(atPath: fullPath),
                           let attrs = try? FileManager.default.attributesOfItem(atPath: fullPath),
                           let size = attrs[.size] as? Int, size == data.count {
                            NyxelActivityLog.record("DIAG iOS 27+ probe atomic write VERIFIED OK bytes=\(data.count)")
                            return nil
                        }
                        NyxelActivityLog.record("DIAG iOS 27+ probe atomic write returned OK but VERIFICATION FAILED")
                    } catch let atomicError {
                        NyxelActivityLog.record("DIAG iOS 27+ probe write FAILED: \(atomicError.localizedDescription)")
                    }
                    DavizinProbeRelease(&probeResult)
                } else {
                    NyxelActivityLog.record("DIAG probe sin VPN FALLÓ: \(probeDetail)")
                }
            }

            // ── PASO B: AirLift via VPN (fallback) ──
            var airliftNote = "AirLift: no disponible"
            if Self.airLiftFailedOnce {
                airliftNote = "AirLift: skipped (failed previously in this session)"
                NyxelActivityLog.record("DIAG AirLift write skipped (failed previously in this session)")
            } else if NixelAirLiftFileChannel.isAvailable {
                switch NixelAirLiftFileChannel.write(data, toRelativePath: relPath, bundleID: bundleID) {
                case .success:
                    // VERIFICACIÓN: leer el archivo de vuelta para confirmar que aterrizó
                    if data.count < 102400 {
                        switch NixelAirLiftFileChannel.read(relativePath: relPath, bundleID: bundleID) {
                        case .success(let readBack):
                            if readBack.count == data.count {
                                NyxelActivityLog.record("DIAG AirLift write VERIFIED OK bytes=\(data.count)")
                                return nil
                            } else {
                                NyxelActivityLog.record("DIAG AirLift write FALSE SUCCESS: wrote \(data.count) but read back \(readBack.count) bytes")
                                airliftNote = "AirLift write no verificado (size \(data.count) vs \(readBack.count))"
                            }
                        case .failure(let readErr):
                            NyxelActivityLog.record("DIAG AirLift write FALSE SUCCESS: read-back failed: \(readErr.message)")
                            airliftNote = "AirLift write no verificado (\(readErr.message))"
                        }
                    } else {
                        NyxelActivityLog.record("DIAG AirLift write OK (sin verificación, archivo grande \(data.count) bytes)")
                        return nil
                    }
                case .failure(let error):
                    Self.airLiftFailedOnce = true
                    airliftNote = "AirLift fallo: \(error.message)"
                    NyxelActivityLog.record("AirLift write fallo (\(relPath)): \(error.message); intentando bad_query fallback")
                }
            }

            // ── PASO C: bad_query clásico + escritura directa (legacy fallback) ──
            guard !container.isEmpty else {
                NyxelActivityLog.record("DIAG fallback omitido: container vacio")
                return ContainerWriteError(
                    airliftNote: airliftNote,
                    directError: NSError(domain: "Davizin", code: -27, userInfo: [
                        NSLocalizedDescriptionKey: "Probe y AirLift fallaron, no hay container para fallback."
                    ])
                )
            }
            NyxelActivityLog.record("DIAG iOS 27+ bad_query legacy fallback para \(relPath)")
            let handleRoot = DavizinGrantContainerAccess(container)
            let handleDir = DavizinGrantContainerAccess(parentDir)
            let handleFile = DavizinGrantContainerAccess(fullPath)
            NyxelActivityLog.record("DIAG bad_query handles: root=\(handleRoot) dir=\(handleDir) file=\(handleFile)")
            defer {
                DavizinReleaseContainerGrant(handleFile)
                DavizinReleaseContainerGrant(handleDir)
                DavizinReleaseContainerGrant(handleRoot)
            }

            try? FileManager.default.createDirectory(atPath: parentDir, withIntermediateDirectories: true)
            let url = URL(fileURLWithPath: fullPath)
            do {
                try data.write(to: url, options: [])
                if FileManager.default.fileExists(atPath: fullPath) {
                    NyxelActivityLog.record("DIAG iOS 27+ bad_query direct write VERIFIED OK bytes=\(data.count)")
                    return nil
                }
                NyxelActivityLog.record("DIAG iOS 27+ bad_query write returned OK pero archivo NO existe")
            } catch {
                NyxelActivityLog.record("DIAG iOS 27+ bad_query write threw: \(error.localizedDescription)")
            }
            do {
                try data.write(to: url, options: .atomic)
                if FileManager.default.fileExists(atPath: fullPath) {
                    NyxelActivityLog.record("DIAG iOS 27+ bad_query atomic write VERIFIED OK bytes=\(data.count)")
                    return nil
                }
                NyxelActivityLog.record("DIAG iOS 27+ bad_query atomic write returned OK pero archivo NO existe")
            } catch let atomicError {
                NyxelActivityLog.record("DIAG iOS 27+ ALL methods FAILED: \(atomicError.localizedDescription)")
                return ContainerWriteError(airliftNote: airliftNote, directError: atomicError)
            }
            return ContainerWriteError(
                airliftNote: airliftNote,
                directError: NSError(domain: "Davizin", code: -271, userInfo: [
                    NSLocalizedDescriptionKey: "Todos los métodos fallaron verificación (probe + AirLift + bad_query)"
                ])
            )
        }

        // --- iOS <= 26: intentar AirLift como optimizacion, fallback a MCM directo ---
        let handleRoot = DavizinGrantContainerAccess(container)
        let handleDir = DavizinGrantContainerAccess(parentDir)
        let handleFile = DavizinGrantContainerAccess(fullPath)
        defer {
            DavizinReleaseContainerGrant(handleFile)
            DavizinReleaseContainerGrant(handleDir)
            DavizinReleaseContainerGrant(handleRoot)
        }

        var airliftNote = "AirLift: sin registro de pairing guardado"
        if NixelAirLiftFileChannel.isAvailable {
            switch NixelAirLiftFileChannel.write(data, toRelativePath: relPath, bundleID: bundleID) {
            case .success: return nil
            case .failure(let error):
                airliftNote = "AirLift fallo: \(error.message)"
                NyxelActivityLog.record("AirLift write fallo (\(relPath)): \(error.message); usando metodo directo")
            }
        }

        let url = URL(fileURLWithPath: fullPath)
        do {
            try data.write(to: url, options: [])
            return nil
        } catch {
            do {
                try data.write(to: url, options: .atomic)
                return nil
            } catch let atomicError {
                return ContainerWriteError(airliftNote: airliftNote, directError: atomicError)
            }
        }
    }

    private static func readFromContainer(
        relPath: String,
        container: String,
        bundleID: String,
        onFailure: ((String) -> Void)? = nil
    ) -> Data? {
        let fullPath = container + "/" + relPath
        let parentDir = (fullPath as NSString).deletingLastPathComponent

        let pairingRequired = requiresPairingTransportOnCurrentDevice()

        NyxelActivityLog.record("DIAG readFromContainer relPath=\(relPath) pairingRequired=\(pairingRequired)")

        // --- iOS 27+: bad_query + lectura directa PRIMERO, AirLift como fallback ---
        if pairingRequired {
            if !container.isEmpty {
                NyxelActivityLog.record("DIAG iOS 27+ bad_query read directo para \(relPath)")
                let handleRoot = DavizinGrantContainerAccess(container)
                let handleDir = DavizinGrantContainerAccess(parentDir)
                let handleFile = DavizinGrantContainerAccess(fullPath)
                defer {
                    DavizinReleaseContainerGrant(handleFile)
                    DavizinReleaseContainerGrant(handleDir)
                    DavizinReleaseContainerGrant(handleRoot)
                }
                let url = URL(fileURLWithPath: fullPath)
                do {
                    let data = try Data(contentsOf: url)
                    NyxelActivityLog.record("DIAG iOS 27+ bad_query read OK bytes=\(data.count)")
                    return data
                } catch {
                    NyxelActivityLog.record("DIAG iOS 27+ bad_query read failed: \(error.localizedDescription), trying AirLift fallback")
                }
            }

            if NixelAirLiftFileChannel.isAvailable && !Self.airLiftFailedOnce {
                switch NixelAirLiftFileChannel.read(relativePath: relPath, bundleID: bundleID) {
                case .success(let data):
                    NyxelActivityLog.record("DIAG read succeeded via AirLift fallback bytes=\(data.count)")
                    return data
                case .failure(let error):
                    Self.airLiftFailedOnce = true
                    NyxelActivityLog.record("DIAG AirLift fallback read also failed: \(error.message)")
                }
            } else if Self.airLiftFailedOnce {
                NyxelActivityLog.record("DIAG AirLift read skipped (failed previously in this session)")
            }

            let detail = container.isEmpty ? "container vacio, sin bad_query ni AirLift" : "bad_query y AirLift fallaron"
            onFailure?(detail)
            return nil
        }

        // --- iOS <= 26: intentar AirLift, fallback a lectura directa ---
        if NixelAirLiftFileChannel.isAvailable {
            switch NixelAirLiftFileChannel.read(relativePath: relPath, bundleID: bundleID) {
            case .success(let data):
                NyxelActivityLog.record("DIAG read succeeded via AirLift bytes=\(data.count)")
                return data
            case .failure(let error):
                NyxelActivityLog.record("DIAG AirLift read failed, falling back to direct: \(error.message)")
            }
        }

        let handleRoot = DavizinGrantContainerAccess(container)
        let handleDir = DavizinGrantContainerAccess(parentDir)
        let handleFile = DavizinGrantContainerAccess(fullPath)
        defer {
            DavizinReleaseContainerGrant(handleFile)
            DavizinReleaseContainerGrant(handleDir)
            DavizinReleaseContainerGrant(handleRoot)
        }

        let url = URL(fileURLWithPath: fullPath)
        do {
            let data = try Data(contentsOf: url)
            NyxelActivityLog.record("DIAG read succeeded via direct I/O bytes=\(data.count)")
            return data
        } catch {
            NyxelActivityLog.record("DIAG direct read failed relPath=\(relPath) error=\(error.localizedDescription)")
            onFailure?(error.localizedDescription)
            return nil
        }
    }

    /// Comprueba si el bundle está instalado y accesible en el sistema verificado.
    /// Esta función solo informa el estado; no modifica archivos ni intenta inyectar.
    static func isBundleAvailable(for game: DavizinGame) -> Bool {
        guard NyxelSupportPolicy.isCurrentSystemSupported else { return false }
        var error: NSString?
        guard let container = DavizinGetContainerPath(bundleID(for: game), &error) else { return false }
        return FileManager.default.fileExists(atPath: container)
    }

    /// Ruta del Worker para cada modo y juego (descarga desde KV).
    /// Free Fire MAX usa slots base; Free Fire normal usa el sufijo _ff.
    private static func remoteSlot(for mode: DavizinMode, game: DavizinGame) -> String {
        return game == .freeFire ? mode.id + "_ff" : mode.id
    }

    /// Deriva una clave AES-256 temporal desde la sesión efímera del Worker.
    /// No existe una clave de recursos permanente dentro de la IPA.
    private static func cacheKey(session: String) -> SymmetricKey {
        let material = Data(("dzcache:session:" + session).utf8)
        let digest = SHA256.hash(data: material)
        return SymmetricKey(data: Data(digest))
    }

    /// Un cache_res valido siempre empieza con la firma ASCII "UnityFS".
    private static func isUnityFS(_ data: Data) -> Bool {
        let sig: [UInt8] = [0x55, 0x6e, 0x69, 0x74, 0x79, 0x46, 0x53] // "UnityFS"
        guard data.count >= sig.count else { return false }
        return Array(data.prefix(sig.count)) == sig
    }

    /// Descifra un blob AES-GCM con formato [12 bytes IV][ciphertext+tag].
    /// Devuelve nil si el blob no es válido o la clave no corresponde.
    private static func decrypt(_ blob: Data, session: String) -> Data? {
        guard blob.count > 12 + 16 else { return nil }
        // Normalizar a un Data con indices desde 0 (una respuesta de red puede no estarlo,
        // y CryptoKit falla silenciosamente si los indices no arrancan en 0).
        let clean = Data(blob)
        // Separar manualmente: [nonce 12][ciphertext ...][tag 16]
        let nonceData = clean.prefix(12)
        let tagData = clean.suffix(16)
        let cipherData = clean.dropFirst(12).dropLast(16)
        do {
            let nonce = try AES.GCM.Nonce(data: nonceData)
            let sealed = try AES.GCM.SealedBox(nonce: nonce,
                                               ciphertext: Data(cipherData),
                                               tag: Data(tagData))
            let plain = try AES.GCM.open(sealed, using: cacheKey(session: session))
            return plain
        } catch {
            return nil
        }
    }

    /// Actualiza opcionalmente el nombre de destino. Si falla, conserva el respaldo local.
    private static func refreshDestinationFileName(for game: DavizinGame, key: String, hwid: String) {
        guard let url = URL(string: kConfigURL) else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(key, forHTTPHeaderField: "X-DZ-Key")
        request.setValue(hwid, forHTTPHeaderField: "X-DZ-HWID")
        KeyValidator.applySecurityHeaders(to: &request)
        request.timeoutInterval = 8
        let semaphore = DispatchSemaphore(value: 0)
        NyxelCertPinning.shared.session.dataTask(with: request) { data, response, _ in
            defer { semaphore.signal() }
            guard let http = response as? HTTPURLResponse, http.statusCode == 200,
                  let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let destinations = json["destinations"] as? [String: String] else { return }
            let name = game == .freeFireMax ? destinations["freeFireMax"] : destinations["freeFire"]
            guard let candidate = name, isSafeAssetFileName(candidate) else { return }
            let defaultsKey = game == .freeFireMax ? "dz_active_dest_max" : "dz_active_dest_normal"
            UserDefaults.standard.set(candidate, forKey: defaultsKey)
        }.resume()
        _ = semaphore.wait(timeout: .now() + 9)
    }

    /// Descarga el cache_res del modo desde el Worker. Devuelve el contenido YA DESCIFRADO.
    private static func downloadResource(for mode: DavizinMode, game: DavizinGame, key: String, hwid: String) -> Data? {
        guard !key.isEmpty else {
            NyxelActivityLog.record("DIAG download: key vacía")
            return nil
        }
        guard let session = KeyValidator.currentSessionToken, !session.isEmpty else {
            NyxelActivityLog.record("DIAG download: sin session token")
            return nil
        }
        let slot = remoteSlot(for: mode, game: game)
        // Mismo host (dz): el worker rutea /holo-avatar al contenido de HOLO_KV
        // y /avatar al cache normal. Si no detectamos bien el tipo, el server
        // responde 404 y el flujo falla con 'Descarga fallida'.
        let avatarPath = DavizinModeCatalog.isHologramMode(mode) ? "/holo-avatar/" : "/avatar/"
        guard let url = URL(string: "\(kCacheBaseURL)\(avatarPath)\(slot)") else {
            NyxelActivityLog.record("DIAG download: URL inválida para slot=\(slot)")
            return nil
        }

        NyxelActivityLog.record("DIAG download: GET \(avatarPath)\(slot) mode.id=\(mode.id)")

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue(key, forHTTPHeaderField: "X-DZ-Key")
        request.setValue(hwid, forHTTPHeaderField: "X-DZ-HWID")
        KeyValidator.applySecurityHeaders(to: &request)
        request.timeoutInterval = 20

        let semaphore = DispatchSemaphore(value: 0)
        var result: Data?

        let task = NyxelCertPinning.shared.session.dataTask(with: request) { data, response, _ in
            defer { semaphore.signal() }
            let http = response as? HTTPURLResponse
            let status = http?.statusCode ?? -1
            let bodyLen = data?.count ?? 0

            guard status == 200 else {
                let body = data.flatMap { String(data: $0, encoding: .utf8) } ?? "(nil)"
                NyxelActivityLog.record("DIAG download: HTTP \(status) body=\(String(body.prefix(120))) slot=\(slot)")
                return
            }
            guard let data = data, data.count > 28 else {
                NyxelActivityLog.record("DIAG download: datos insuficientes \(bodyLen) bytes slot=\(slot)")
                return
            }

            if let plain = decrypt(data, session: session) {
                NyxelActivityLog.record("DIAG download: OK descifrado \(plain.count) bytes slot=\(slot)")
                result = plain
            } else {
                NyxelActivityLog.record("DIAG download: descifrado falló \(data.count) bytes slot=\(slot)")
            }
        }
        task.resume()
        if semaphore.wait(timeout: .now() + 22) == .timedOut {
            NyxelActivityLog.record("DIAG download: timeout 22s slot=\(slot)")
        }
        return result
    }

    static func checkIsInjected(bundleID: String) -> Bool {
        var err: NSString?
        guard let container = DavizinGetContainerPath(bundleID, &err) else { return false }
        return FileManager.default.fileExists(atPath: container + "/" + kBaseFolder)
    }

	static func inject(game: DavizinGame, mode: DavizinMode, key: String, hwid: String) -> InjectorResult {
		defer { NyxelActivityLog.record("inject() completó (defer)") }

		DavizinMCMResetDiagnostic()
		let gameLabel = game == .freeFireMax ? "FF Max" : "FF Normal"
		NyxelActivityLog.record("inject() iniciando — juego=\(gameLabel) modo=\(mode.id) build=\(KeyValidator.getAppBuild())")

		do {
			sendErrorNotification("Verificando", "Sistema")

			guard NyxelSupportPolicy.isCurrentSystemSupported else {
				let msg = "Sistema no compatible con esta versión."
				sendErrorNotification("Error", "Sistema no compatible")
				throw NSError(domain: "Davizin", code: -1, userInfo: [NSLocalizedDescriptionKey: msg])
			}

			sendErrorNotification("OK", "Sistema compatible")

			sendErrorNotification("Preparando", "Canal de acceso")

			let fm = FileManager.default
        let bundleID = bundleID(for: game)
        sendErrorNotification("OK", "Entorno identificado")

        sendErrorNotification("Conectando", "Acceso al juego")

        var mcmErr: String?
        var resolvedContainer: String?

        if requiresPairingTransportOnCurrentDevice() {
            // iOS 27+: cache → Discovery (rápido) → MCM corto 3s → AirLift InstProxy
            if let cached = Self.cachedContainerPath(for: bundleID) {
                resolvedContainer = cached
                NyxelActivityLog.record("DIAG container from cache: \(cached)")
            }
            if resolvedContainer == nil, let discovered = DavizinDiscoverContainerPath(bundleID) {
                resolvedContainer = discovered
                Self.cacheContainerPath(discovered, for: bundleID)
                NyxelActivityLog.record("DIAG container via Discovery (fast): \(discovered)")
            }
            if resolvedContainer == nil,
               let short = Self.getContainerPathWithTimeout(bundleID: bundleID, timeout: 3, error: &mcmErr) {
                resolvedContainer = short
                Self.cacheContainerPath(short, for: bundleID)
                NyxelActivityLog.record("DIAG container via MCM (3s): \(short)")
            }
            if resolvedContainer == nil, let airLiftContainer = Self.resolveContainerViaAirLift(bundleID: bundleID) {
                resolvedContainer = airLiftContainer
                Self.cacheContainerPath(airLiftContainer, for: bundleID)
                NyxelActivityLog.record("DIAG container via AirLift InstProxy: \(airLiftContainer)")
            }
        } else {
            // iOS <= 26: MCM con timeout normal
            resolvedContainer = Self.getContainerPathWithTimeout(bundleID: bundleID, timeout: 25, error: &mcmErr)
        }

        let container: String
        if let c = resolvedContainer {
            container = c
            sendErrorNotification("OK", "Acceso al juego establecido")
        } else if requiresPairingTransportOnCurrentDevice() && NixelAirLiftFileChannel.isAvailable {
            container = "/private/var/containers/Bundle/Application/AIRLIFT-TRANSPORT"
            NyxelActivityLog.record("Usando canal alternativo de acceso")
            sendErrorNotification("OK", "Canal alternativo activo")
        } else {
            let diag = DavizinMCMLastDiagnostic() ?? "sin diagnóstico"
            NyxelActivityLog.record("MCM falló: \(mcmErr ?? "nil") | diag: \(diag)")
            sendErrorNotification("Error", "No se pudo acceder al juego")
            return InjectorResult(success: false, message: "No se encontró el contenedor del juego. Verifica que esté instalado.")
        }

        // Red en paralelo: refresh del destino + descarga del recurso son independientes.
        sendErrorNotification("Sincronizando", "Configuración remota")
        NyxelActivityLog.record("DIAG PASO 5+6 red en paralelo (refresh + download)...")
        let netGroup = DispatchGroup()
        var downloadedData: Data?

        netGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            Self.refreshDestinationFileName(for: game, key: key, hwid: hwid)
            netGroup.leave()
        }

        netGroup.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            downloadedData = Self.downloadResource(for: mode, game: game, key: key, hwid: hwid)
            netGroup.leave()
        }

        netGroup.wait()
        sendErrorNotification("OK", "Configuración sincronizada")

        sendErrorNotification("Descargando", "Configuración del modo")
        guard let finalData = downloadedData else {
            sendErrorNotification("Error", "Descarga fallida")
            return InjectorResult(success: false, message: "No se pudo descargar la configuración del servidor.")
        }

        guard finalData.count > 1000 else {
            sendErrorNotification("Error", "Configuración inválida")
            return InjectorResult(success: false, message: "La configuración descargada es inválida. Intenta de nuevo.")
        }

        sendErrorNotification("OK", "Configuración descargada")

        sendErrorNotification("Preparando", "Rutas de archivos")
        let activeRel = destPathRel(for: game, mode: mode)
        let destPath   = container + "/" + activeRel
        let destDir    = (destPath as NSString).deletingLastPathComponent
        try? fm.createDirectory(atPath: destDir, withIntermediateDirectories: true)
        sendErrorNotification("OK", "Rutas preparadas")

        sendErrorNotification("Guardando", "Respaldo de seguridad")
        let backupRel = disguisedBackupPath(for: activeRel)
        let backupURL: URL
        do {
            backupURL = try localRestoreBackupURL(for: game, relativePath: activeRel)
        } catch {
            sendErrorNotification("Error", "Respaldo no preparado")
            return InjectorResult(success: false, message: "No se pudo preparar el respaldo de seguridad.")
        }

        let previousPath = UserDefaults.standard.string(forKey: activePathKey(for: game))
        let previousRestoreWasConfirmed = UserDefaults.standard.bool(forKey: restoreCompletedKey(for: game))
        var originalData: Data?
        var originalReadFailure: String?
        if fm.fileExists(atPath: backupURL.path) {
            guard let savedOriginal = try? Data(contentsOf: backupURL), !savedOriginal.isEmpty else {
                sendErrorNotification("Error", "Respaldo existente dañado")
                return InjectorResult(success: false, message: "El respaldo existente no se puede leer. No se modificó el juego.")
            }
            originalData = savedOriginal
            NyxelActivityLog.record("Respaldo previo encontrado (\(savedOriginal.count) bytes)")
        } else if let legacyBackup = readFromContainer(relPath: backupRel, container: container, bundleID: bundleID), !legacyBackup.isEmpty {
            originalData = legacyBackup
            NyxelActivityLog.record("Respaldo anterior encontrado; se migrará")
        } else if previousPath == activeRel && !previousRestoreWasConfirmed {
            sendErrorNotification("Error", "Sesión anterior pendiente")
            return InjectorResult(success: false, message: "Hay una sesión anterior sin restaurar. Limpia primero antes de volver a inyectar.")
        } else if previousPath == activeRel && UserDefaults.standard.bool(forKey: originalMissingKey(for: game)) {
            sendErrorNotification("Error", "Original ausente")
            return InjectorResult(success: false, message: "No se encontró el archivo original. Reinstala o repara los archivos del juego.")
        } else {
            originalData = readFromContainer(
                relPath: activeRel,
                container: container,
                bundleID: bundleID,
                onFailure: { originalReadFailure = $0 }
            )
        }

        let originalWasMissing: Bool
        if let original = originalData {
            guard !original.isEmpty else {
                sendErrorNotification("Error", "Original vacío")
                return InjectorResult(success: false, message: "El archivo original está vacío. Reinstala el juego.")
            }
            do {
                try saveLocalRestoreBackup(original, to: backupURL)
                guard let verifiedBackup = try? Data(contentsOf: backupURL), verifiedBackup == original else {
                    throw NSError(domain: "NyxelRestore", code: 1, userInfo: [NSLocalizedDescriptionKey: "verificación fallida"])
                }
            } catch {
                sendErrorNotification("Error", "Respaldo no guardado")
                return InjectorResult(success: false, message: "No se pudo guardar el respaldo de seguridad.")
            }
            UserDefaults.standard.set(restoreDigest(original), forKey: restoreDigestKey(for: game))
            originalWasMissing = false
            NyxelActivityLog.record("Respaldo de seguridad guardado (\(original.count) bytes)")
        } else if requiresPairingTransportOnCurrentDevice() {
            sendErrorNotification("Error", "Lectura de original fallida")
            NyxelActivityLog.record("DIAG lectura original fallida — juego=\(gameLabel) bundleID=\(bundleID) relPath=\(activeRel) destExists=\(fm.fileExists(atPath: destPath)) backupExists=\(fm.fileExists(atPath: backupURL.path)) container=\(container) motivo=\(originalReadFailure ?? "sin detalle") pairingTransport=true")
            return InjectorResult(success: false, message: "No se pudo leer el archivo original. Revisa la conexión y vuelve a intentar.")
        } else if !fm.fileExists(atPath: destPath) {
            originalWasMissing = true
            NyxelActivityLog.record("DIAG original ausente, se permitirá primera inyección — juego=\(gameLabel) relPath=\(activeRel)")
        } else {
            sendErrorNotification("Error", "Original no legible")
            NyxelActivityLog.record("DIAG original no legible — juego=\(gameLabel) bundleID=\(bundleID) relPath=\(activeRel) destExists=true motivo=\(originalReadFailure ?? "sin detalle") pairingTransport=false")
            return InjectorResult(success: false, message: "No se pudo leer el archivo original del juego.")
        }
        sendErrorNotification("OK", "Respaldo verificado")

        appendActivePath(activeRel, for: game)
        UserDefaults.standard.set(originalWasMissing, forKey: originalMissingKey(for: game))
        UserDefaults.standard.set(false, forKey: restoreCompletedKey(for: game))
        NyxelCleanupFlow.markInjectionWriteStarted(for: game)

        NyxelActivityLog.record("Aplicando configuración...")
        if let error = writeToContainer(finalData, relPath: activeRel, container: container, bundleID: bundleID) {
            sendErrorNotification("Error", "Escritura fallida")
            return InjectorResult(success: false, message: "No se pudo aplicar la configuración. Intenta de nuevo.")
        }

        try? fm.setAttributes([.posixPermissions: 0o644], ofItemAtPath: destPath)

        NyxelCleanupFlow.markInjectionSucceeded(for: game)
        NyxelActivityLog.record("Configuración aplicada correctamente")

        return InjectorResult(success: true,
            message: "¡\(mode.displayName) aplicado! Abre Free Fire, espera 8–10 segundos, vuelve a Nyxel y limpia la sesión.")
		} catch let error as NSError {
			NyxelActivityLog.record("Error interno (NSError): \(error.localizedDescription)")
			return InjectorResult(success: false, message: "Ocurrió un error inesperado. Intenta de nuevo.")
		} catch {
			NyxelActivityLog.record("Error interno (exception): \(error)")
			return InjectorResult(success: false, message: "Ocurrió un error inesperado. Intenta de nuevo.")
		}
    }

    private static func removeLegacyRemoteBackupIfAccessible(container: String, relativePath: String) -> Bool {
        let fileManager = FileManager.default
        let fullPath = container + "/" + relativePath
        let parentPath = (fullPath as NSString).deletingLastPathComponent
        let rootGrant = DavizinGrantContainerAccess(container)
        let parentGrant = DavizinGrantContainerAccess(parentPath)
        let fileGrant = DavizinGrantContainerAccess(fullPath)
        defer {
            DavizinReleaseContainerGrant(fileGrant)
            DavizinReleaseContainerGrant(parentGrant)
            DavizinReleaseContainerGrant(rootGrant)
        }
        if NyxelDeviceInfo.versionTuple.major >= 26 && [rootGrant, parentGrant, fileGrant].contains(where: { $0 < 0 }) {
            return false
        }
        guard fileManager.fileExists(atPath: fullPath) else { return false }
        do {
            try fileManager.removeItem(atPath: fullPath)
            return !fileManager.fileExists(atPath: fullPath)
        } catch {
            NyxelActivityLog.record("No se pudo retirar el respaldo remoto heredado: \(error.localizedDescription)")
            return false
        }
    }

    /// Devuelve true si el extra quedo verificadamente restaurado, false si
    /// no se pudo (por falta de backup, falla de write, o falla de verificacion).
    /// El caller usa esto para saber si debe limpiar el tracking de ese path o
    /// conservarlo para que el usuario pueda reintentar.
    private static func restoreExtraPath(game: DavizinGame, activeRel: String, container: String, bundleID: String) -> Bool {
        let fm = FileManager.default
        guard let backupURL = try? localRestoreBackupURL(for: game, relativePath: activeRel) else {
            NyxelActivityLog.record("Multi-clean: no backup URL para \(activeRel)")
            return false
        }
        guard fm.fileExists(atPath: backupURL.path),
              let backupData = try? Data(contentsOf: backupURL),
              !backupData.isEmpty else {
            // Sin backup local: puede ser que ya se restauró antes O que el
            // backup se perdió. Verificamos el archivo real en el contenedor:
            //  - Si el archivo NO existe → realmente no hay nada que limpiar.
            //  - Si el archivo SÍ existe → no podemos saber si es original o
            //    inyectado, retornar false para que quede en tracking y el
            //    usuario reciba aviso de "sin respaldo".
            let fullPath = container + "/" + activeRel
            if !fm.fileExists(atPath: fullPath) {
                NyxelActivityLog.record("Multi-clean: sin backup y archivo ausente para \(activeRel), limpio")
                return true
            }
            NyxelActivityLog.record("Multi-clean: sin backup pero archivo presente para \(activeRel) — no se puede verificar, se conserva en tracking")
            return false
        }
        if let error = writeToContainer(backupData, relPath: activeRel, container: container, bundleID: bundleID) {
            NyxelActivityLog.record("Multi-clean: fallo restaurar \(activeRel): \(error.localizedDescription)")
            return false
        }
        // Verificar: leer de vuelta y comparar con el backup.
        guard let readBack = readFromContainer(relPath: activeRel, container: container, bundleID: bundleID),
              readBack == backupData else {
            NyxelActivityLog.record("Multi-clean: verificacion fallida para \(activeRel) — se conserva backup")
            return false
        }
        try? fm.removeItem(at: backupURL)
        NyxelActivityLog.record("Multi-clean: restaurado \(activeRel)")
        return true
    }

    static func uninjectMode(game: DavizinGame, mode: DavizinMode) -> InjectorResult {
        let targetRel = destPathRel(for: game, mode: mode)
        guard storedActivePaths(for: game).contains(targetRel) else {
            return InjectorResult(success: true, message: "Este modo ya está limpio.")
        }

        let fm = FileManager.default
        let bID = bundleID(for: game)
        var mcmErr: NSString?
        guard let container = DavizinGetContainerPath(bID, &mcmErr) else {
            return InjectorResult(success: false, message: (mcmErr as String?) ?? "Container no encontrado")
        }

        // Restaurar con verificación byte-a-byte: escribe → lee → compara.
        // Si la verify falla, NO borramos el backup y NO quitamos del tracking,
        // para que el usuario pueda volver a pulsar Limpiar y reintentar.
        if let backupURL = try? localRestoreBackupURL(for: game, relativePath: targetRel),
           fm.fileExists(atPath: backupURL.path),
           let backupData = try? Data(contentsOf: backupURL),
           !backupData.isEmpty {
            if let error = writeToContainer(backupData, relPath: targetRel, container: container, bundleID: bID) {
                return InjectorResult(success: false, message: "No se pudo restaurar \(mode.displayName): \(error.localizedDescription)")
            }
            // VERIFY: lee de vuelta y compara con el backup original.
            guard let readBack = readFromContainer(relPath: targetRel, container: container, bundleID: bID),
                  readBack == backupData else {
                NyxelActivityLog.record("uninjectMode: verificación fallida para \(targetRel) — se conserva backup y tracking")
                return InjectorResult(success: false, message: "La restauración de \(mode.displayName) no se pudo verificar. El respaldo se conserva; intenta limpiar de nuevo.")
            }
            try? fm.removeItem(at: backupURL)
            NyxelActivityLog.record("uninjectMode: restauración verificada \(targetRel) (\(backupData.count)B)")
        } else {
            let backupRel = disguisedBackupPath(for: targetRel)
            if let legacyData = readFromContainer(relPath: backupRel, container: container, bundleID: bID), !legacyData.isEmpty {
                if let error = writeToContainer(legacyData, relPath: targetRel, container: container, bundleID: bID) {
                    return InjectorResult(success: false, message: "No se pudo restaurar \(mode.displayName): \(error.localizedDescription)")
                }
                // VERIFY también el camino legacy.
                guard let readBack = readFromContainer(relPath: targetRel, container: container, bundleID: bID),
                      readBack == legacyData else {
                    NyxelActivityLog.record("uninjectMode: verificación fallida (legacy) para \(targetRel)")
                    return InjectorResult(success: false, message: "La restauración de \(mode.displayName) no se pudo verificar (respaldo heredado). Intenta de nuevo.")
                }
                NyxelActivityLog.record("uninjectMode: restauración legacy verificada \(targetRel)")
            } else {
                NyxelActivityLog.record("uninjectMode: sin respaldo para \(targetRel), limpiando tracking")
            }
        }

        removeActivePath(targetRel, for: game)
        NyxelActivityLog.record("Modo \(mode.displayName) restaurado individualmente (\(targetRel))")

        let remaining = storedActivePaths(for: game).count
        let msg = remaining > 0
            ? "\(mode.displayName) desactivado. Quedan \(remaining) modo(s) activo(s)."
            : "\(mode.displayName) desactivado. Sesión limpia."
        return InjectorResult(success: true, message: msg)
    }

    static func uninject(game: DavizinGame) -> InjectorResult {
        let fm = FileManager.default
        let bundleID = bundleID(for: game)

        var mcmErr: NSString?
        let container: String
        if let mcmContainer = DavizinGetContainerPath(bundleID, &mcmErr) {
            container = mcmContainer
        } else if requiresPairingTransportOnCurrentDevice() && NixelAirLiftFileChannel.isAvailable {
            container = "/private/var/containers/Bundle/Application/AIRLIFT-TRANSPORT"
            NyxelActivityLog.record("uninject: acceso alternativo activado")
        } else {
            return InjectorResult(success: false,
                message: "No se pudo acceder al juego. Verifica que esté instalado.")
        }

        let allPaths = storedActivePaths(for: game)
        let activeRel = UserDefaults.standard.string(forKey: activePathKey(for: game)).flatMap { isSafeRelativePath($0) ? $0 : nil } ?? legacyDestPathRel(for: game)

        // Restaurar los extras ANTES del primario. Tracking: solo los que
        // quedaron verificadamente restaurados se quitan de active paths al
        // final. Los que fallaron permanecen y el usuario puede volver a
        // intentar limpiar para reintentar.
        var extrasFailed: [String] = []
        var extrasRestored: [String] = []
        for extraPath in allPaths where extraPath != activeRel {
            if restoreExtraPath(game: game, activeRel: extraPath, container: container, bundleID: bundleID) {
                extrasRestored.append(extraPath)
            } else {
                extrasFailed.append(extraPath)
            }
        }
        let destPath   = container + "/" + activeRel
        let backupRel = disguisedBackupPath(for: activeRel)
        let backupURL: URL
        do {
            backupURL = try localRestoreBackupURL(for: game, relativePath: activeRel)
        } catch {
            return InjectorResult(success: false, message: "No se pudo acceder al respaldo de seguridad.")
        }

        var backupData: Data?
        var cameFromLegacyRemoteBackup = false
        if fm.fileExists(atPath: backupURL.path) {
            guard let localData = try? Data(contentsOf: backupURL), !localData.isEmpty else {
                return InjectorResult(success: false, message: "El respaldo está dañado o vacío. Reinstala el juego para restaurar.")
            }
            backupData = localData
        } else if let legacyData = readFromContainer(relPath: backupRel, container: container, bundleID: bundleID), !legacyData.isEmpty {
            do {
                try saveLocalRestoreBackup(legacyData, to: backupURL)
                backupData = legacyData
                cameFromLegacyRemoteBackup = true
                NyxelActivityLog.record("Respaldo heredado migrado antes de restaurar")
            } catch {
                return InjectorResult(success: false, message: "No se pudo preparar el respaldo para restaurar.")
            }
        }

        if let original = backupData {
            if let error = writeToContainer(original, relPath: activeRel, container: container, bundleID: bundleID) {
                return InjectorResult(success: false,
                    message: "No se pudo restaurar el archivo original. Intenta limpiar de nuevo.")
            }
            guard let restored = readFromContainer(relPath: activeRel, container: container, bundleID: bundleID), restored == original else {
                NyxelActivityLog.record("Limpieza no confirmada: verificación fallida — primario=\(activeRel)")
                return InjectorResult(success: false, message: "La restauración no se pudo verificar. El respaldo se conserva; intenta limpiar de nuevo.")
            }

            // Log explícito del primario restaurado (antes no aparecía en el log,
            // solo los extras se logueaban en restoreExtraPath, y por eso parecía
            // que solo se limpiaba 1 de 2 cuando en realidad se limpiaban los 2).
            NyxelActivityLog.record("Multi-clean: restaurado \(activeRel) [primario \(original.count)B]")

            UserDefaults.standard.set(restoreDigest(original), forKey: restoreDigestKey(for: game))
            UserDefaults.standard.set(false, forKey: originalMissingKey(for: game))
            // restoreCompletedKey se setea SOLO si no quedaron extras fallidos.
            // Si quedan, la sesión NO está limpia y el usuario debe reintentar.
            if extrasFailed.isEmpty {
                UserDefaults.standard.set(true, forKey: restoreCompletedKey(for: game))
            }
            do {
                try fm.removeItem(at: backupURL)
            } catch {
                return InjectorResult(success: false, message: "Archivo restaurado, pero no se pudo completar la limpieza del respaldo.")
            }

            // Solo limpia del tracking los paths que SI quedaron restaurados:
            // el primario (ya verificado arriba) + los extras exitosos. Los
            // extras que fallaron se mantienen en active paths para que
            // activeInjectionCount los cuente y un siguiente Clean los retome.
            var toClear = Set(extrasRestored)
            toClear.insert(activeRel)
            let remaining = allPaths.filter { !toClear.contains($0) }
            setStoredActivePaths(remaining, for: game)

            let extraCount = extrasRestored.count
            let totalRestored = extraCount + 1
            var message: String
            if !extrasFailed.isEmpty {
                // Algo no limpio: el usuario DEBE saberlo.
                message = "Restauración parcial: \(totalRestored) modo(s) limpiados, \(extrasFailed.count) con error. Pulsa Limpiar de nuevo para reintentar."
                NyxelActivityLog.record("uninject: parcial, fallaron \(extrasFailed.count) extras: \(extrasFailed.joined(separator: ", "))")
                NyxelActivityLog.record("Multi-clean RESUMEN: \(totalRestored) OK, \(extrasFailed.count) FALLÓ — el usuario debe pulsar Limpiar otra vez")
            } else if extraCount > 0 {
                message = "Todas las sesiones restauradas (\(totalRestored) archivos). Sesión limpia."
                NyxelActivityLog.record("Multi-clean RESUMEN: \(totalRestored)/\(totalRestored) archivos restaurados OK — Sesión limpia")
            } else {
                message = "Sesión limpia. Puedes volver a abrir el juego."
                NyxelActivityLog.record("Clean RESUMEN: 1/1 archivo restaurado OK (\(activeRel)) — Sesión limpia")
            }
            if cameFromLegacyRemoteBackup && !removeLegacyRemoteBackupIfAccessible(container: container, relativePath: backupRel) {
                message += " Se conservó una copia de respaldo adicional."
                NyxelActivityLog.record("Restauración completa; copia heredada conservada")
            }
            // Reportar success=true solo si no hubo fallos; si hubo, succeed
            // igualmente pero con mensaje explicito para que la UI muestre
            // alerta y el usuario reintente.
            return InjectorResult(success: extrasFailed.isEmpty, message: message)
        }

        let expectedDigest = UserDefaults.standard.string(forKey: restoreDigestKey(for: game))
        if UserDefaults.standard.bool(forKey: restoreCompletedKey(for: game)),
           let expectedDigest,
           let current = readFromContainer(relPath: activeRel, container: container, bundleID: bundleID),
           restoreDigest(current) == expectedDigest {
            UserDefaults.standard.set(false, forKey: originalMissingKey(for: game))
            // Solo quitar del tracking los paths verificadamente restaurados
            // (primario activeRel + extras que volvieron OK). NO hacer
            // clearAllActivePaths: si queda algún extra sucio, debe permanecer
            // en tracking para que el próximo Clean lo retome.
            var cleanedNow = Set(extrasRestored)
            cleanedNow.insert(activeRel)
            let remaining = allPaths.filter { !cleanedNow.contains($0) }
            setStoredActivePaths(remaining, for: game)
            if !extrasFailed.isEmpty {
                NyxelActivityLog.record("Multi-clean RESUMEN: primario ya limpio, \(extrasFailed.count) extras FALLARON — pulsa Limpiar de nuevo")
                return InjectorResult(success: false, message: "Primario ya estaba limpio, pero \(extrasFailed.count) modo(s) extra con error. Pulsa Limpiar de nuevo.")
            }
            return InjectorResult(success: true, message: "Sesión ya limpia. Puedes abrir el juego.")
        }

        if UserDefaults.standard.bool(forKey: originalMissingKey(for: game)) {
            if requiresPairingTransportOnCurrentDevice() {
                return InjectorResult(success: false,
                    message: "No se encontró el respaldo original. Reinstala el juego para restaurar los archivos.")
            }
            let parentPath = (destPath as NSString).deletingLastPathComponent
            let rootGrant = DavizinGrantContainerAccess(container)
            let parentGrant = DavizinGrantContainerAccess(parentPath)
            let fileGrant = DavizinGrantContainerAccess(destPath)
            defer {
                DavizinReleaseContainerGrant(fileGrant)
                DavizinReleaseContainerGrant(parentGrant)
                DavizinReleaseContainerGrant(rootGrant)
            }
            if NyxelDeviceInfo.versionTuple.major >= 26 && [rootGrant, parentGrant, fileGrant].contains(where: { $0 < 0 }) {
                return InjectorResult(success: false, message: "No se pudo acceder al juego para completar la limpieza.")
            }
            do {
                if fm.fileExists(atPath: destPath) { try fm.removeItem(atPath: destPath) }
                guard !fm.fileExists(atPath: destPath) else {
                    return InjectorResult(success: false, message: "No se pudo completar la limpieza. Intenta de nuevo.")
                }
                // Quitar sólo primario + extras restaurados. Si hay extras
                // fallidos, dejarlos en tracking para el próximo Clean.
                var cleanedNow = Set(extrasRestored)
                cleanedNow.insert(activeRel)
                let remaining = allPaths.filter { !cleanedNow.contains($0) }
                setStoredActivePaths(remaining, for: game)
                UserDefaults.standard.set(false, forKey: originalMissingKey(for: game))
                if !extrasFailed.isEmpty {
                    NyxelActivityLog.record("Multi-clean RESUMEN: primario borrado, \(extrasFailed.count) extras FALLARON — pulsa Limpiar de nuevo")
                    return InjectorResult(success: false, message: "Primario limpiado, pero \(extrasFailed.count) modo(s) extra con error. Pulsa Limpiar de nuevo.")
                }
                UserDefaults.standard.set(true, forKey: restoreCompletedKey(for: game))
                return InjectorResult(success: true, message: "Sesión limpia. Puedes volver a abrir el juego.")
            } catch {
                return InjectorResult(success: false, message: "No se pudo completar la limpieza. Intenta de nuevo.")
            }
        }

        return InjectorResult(success: false,
            message: "No se encontró un respaldo para restaurar. Reinstala el juego si es necesario.")
    }

    /// Resultado del chequeo de compatibilidad del dispositivo.
	enum Compat {
		case compatible          // puede acceder al contenedor -> puede inyectar
		case noGameInstalled     // Free Fire no esta instalado
		case notCompatible       // el juego esta pero no se puede acceder (iOS no compatible)
		case unsupportedSystem   // la versión/build del sistema no está verificada
    }

	/// Prueba REAL si el dispositivo puede inyectar, intentando acceder al
	/// contenedor de Free Fire (MAX o normal) via MCM. No inyecta nada.
	/// Intenta verificar si un bundle está instalado enumerando containers
	private static func isBundleInstalledViaEnumeration(_ bundleID: String) -> Bool {
		let fm = FileManager.default
		let appDataRoot = "/var/mobile/Containers/Data/Application"

		guard fm.fileExists(atPath: appDataRoot) else { return false }

		do {
			let containers = try fm.contentsOfDirectory(atPath: appDataRoot)
			for containerDir in containers {
				let metadataPath = "\(appDataRoot)/\(containerDir)/.com.apple.mobile_container_manager.metadata.plist"
				if let metadata = NSDictionary(contentsOfFile: metadataPath),
				   let bid = metadata["MCMMetadataIdentifier"] as? String,
				   bid == bundleID {
					return true
				}
			}
		} catch {
			return false
		}
		return false
	}

	static func checkCompatibility() -> Compat {
		guard NyxelSupportPolicy.isCurrentSystemSupported else {
			return .unsupportedSystem
		}

		// On iOS 27+, sandbox escape is not available, so we can't reliably verify
		// if Free Fire is installed. Instead, trust that if the user got this far,
		// they likely have it installed. Injection will fail clearly if they don't.
		let bundles = DavizinGame.allCases.map(\.bundleID)

        for bid in bundles {
            var err: NSString?
            // Try MCM/bad_query
            if let container = DavizinGetContainerPath(bid, &err) {
                // Found it → definitely compatible
                return .compatible
            }
        }

        // bad_query failed (expected on iOS 27 without kexploit)
        // Try fallback enumeration if possible
        for bid in bundles {
            if isBundleInstalledViaEnumeration(bid) {
                return .compatible
            }
        }

        // Can't verify via filesystem. On iOS 27, this is expected.
        // Return .compatible anyway - if they don't have Free Fire, injection will fail
        // with a clearer error message.
        return .compatible
    }

}
