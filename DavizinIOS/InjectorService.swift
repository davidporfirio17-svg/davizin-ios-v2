import Foundation
import CryptoKit

struct InjectorResult {
    let success: Bool
    let message: String
}

// MARK: - Injection diagnostics (visible log + activity log)
fileprivate func sendErrorNotification(_ title: String, _ body: String) {
    NyxelActivityLog.record("\(title): \(body)")
    let level: NyxelLogStore.Level
    if title.lowercased().contains("error") { level = .error }
    else if title.lowercased().contains("ok") || title.lowercased().contains("listo") { level = .info }
    else { level = .warn }
    NyxelLogStore.shared.append(level, "\(title) · \(body)")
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
private var kConfigURL: String { "https://" + NyxelStringShield.workerHostDZ + NyxelStringShield.pathAppConfig }
private var kFilesBaseURL: String { "https://" + NyxelStringShield.workerHostDZ + NyxelStringShield.pathFiles }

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
    if let saved = UserDefaults.standard.string(forKey: key), !saved.isEmpty {
        if isSafeAssetFileName(saved) { return saved }
        let extracted = (saved as NSString).lastPathComponent
        if isSafeAssetFileName(extracted) { return extracted }
    }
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

// Lista de TODOS los archivos inyectados por juego (modo + holograma + lo que
// quede de sesiones no limpiadas). Antes la limpieza solo seguía una ruta
// (activePathKey), por eso el holograma —que es un SEGUNDO archivo— quedaba
// sin restaurar aunque la app dijera "sesión limpia". Esta lista permite que
// LIMPIAR restaure cada archivo con su propio respaldo.
private struct InjectedEntry: Codable { let rel: String; let missing: Bool }

private func injectedListKey(for game: DavizinGame) -> String {
    return game == .freeFireMax ? "dz_injected_list_max" : "dz_injected_list_normal"
}

private func loadInjectedList(for game: DavizinGame) -> [InjectedEntry] {
    guard let data = UserDefaults.standard.data(forKey: injectedListKey(for: game)),
          let arr = try? JSONDecoder().decode([InjectedEntry].self, from: data) else { return [] }
    return arr
}

private func saveInjectedList(_ list: [InjectedEntry], for game: DavizinGame) {
    if list.isEmpty {
        UserDefaults.standard.removeObject(forKey: injectedListKey(for: game))
        return
    }
    if let data = try? JSONEncoder().encode(list) {
        UserDefaults.standard.set(data, forKey: injectedListKey(for: game))
    }
}

// Agrega (o actualiza, sin duplicar) una ruta inyectada a la lista del juego.
private func recordInjected(rel: String, missing: Bool, for game: DavizinGame) {
    guard isSafeRelativePath(rel) else { return }
    var list = loadInjectedList(for: game)
    list.removeAll { $0.rel == rel }
    list.append(InjectedEntry(rel: rel, missing: missing))
    saveInjectedList(list, for: game)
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


class InjectorService {
    private static let mcmLookupQueue = DispatchQueue(label: "com.davizin.mcm-container-lookup", qos: .userInitiated)


    // Cache del container real para que inyecciones sucesivas no esperen MCM/Discovery.
    private static func cachedContainerPath(for bundleID: String) -> String? {
        guard let path = UserDefaults.standard.string(forKey: "dz_cached_container_" + bundleID),
              !path.isEmpty,
              FileManager.default.fileExists(atPath: path) else { return nil }
        return path
    }
    private static func cacheContainerPath(_ path: String, for bundleID: String) {
        UserDefaults.standard.set(path, forKey: "dz_cached_container_" + bundleID)
    }

    // Último recurso en iOS 27+: pedir el container REAL por AirLift InstProxy
    // (requiere pairing guardado). Esto es lo que hacía la build929 que inyecta bien:
    // sin esto se usaba un path placeholder falso y la lectura del original fallaba.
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

        let deviceVersion = NyxelDeviceInfo.versionTuple
        let pairingRequired = NyxelSupportPolicy.requiresPairingTunnel(
            major: deviceVersion.major,
            minor: deviceVersion.minor,
            patch: deviceVersion.patch,
            build: NyxelSupportPolicy.currentBuild
        )
        NyxelActivityLog.record("DIAG writeToContainer relPath=\(relPath) pairingRequired=\(pairingRequired) airLiftAvailable=\(NixelAirLiftFileChannel.isAvailable) bytes=\(data.count)")

        // iOS 27+: DavizinGrantContainerAccess internamente prueba WQ-SYM
        // (symlink App Group), worse_query partDomain traversal, y bad_query
        // (build 929). Pedimos grants para root/parent/file y escribimos
        // directo con data.write. SIN VPN, SIN pairing. AirLift queda como
        // último recurso y sólo si hay pairing cargado.
        let handleRoot = DavizinGrantContainerAccess(container)
        let handleDir  = DavizinGrantContainerAccess(parentDir)
        let handleFile = DavizinGrantContainerAccess(fullPath)
        defer {
            DavizinReleaseContainerGrant(handleFile)
            DavizinReleaseContainerGrant(handleDir)
            DavizinReleaseContainerGrant(handleRoot)
        }

        let anyGrant = handleRoot >= 0 || handleDir >= 0 || handleFile >= 0

        if pairingRequired && anyGrant {
            NyxelActivityLog.record("DIAG iOS27+ write directo grants=[\(handleRoot),\(handleDir),\(handleFile)]")
            try? FileManager.default.createDirectory(atPath: parentDir, withIntermediateDirectories: true)
            let url = URL(fileURLWithPath: fullPath)
            do {
                try data.write(to: url, options: [])
                let readBack = (try? Data(contentsOf: url))?.count ?? -1
                let verified = readBack == data.count
                NyxelActivityLog.record("DIAG iOS27+ write \(verified ? "VERIFIED OK" : "UNVERIFIED") bytes=\(data.count) readBack=\(readBack)")
                NyxelLogStore.shared.append(verified ? .info : .warn,
                    "Write directo \(verified ? "VERIFIED" : "UNVERIFIED") · esperados=\(data.count) leídos=\(readBack) · \(relPath)")
                if verified { return nil }
            } catch {
                NyxelActivityLog.record("DIAG iOS27+ write directo falló: \(error.localizedDescription)")
                NyxelLogStore.shared.append(.warn, "Write directo falló: \(error.localizedDescription)")
            }
        }

        var airliftNote = "AirLift: sin registro de pairing guardado"
        if NixelAirLiftFileChannel.isAvailable {
            switch NixelAirLiftFileChannel.write(data, toRelativePath: relPath, bundleID: bundleID) {
            case .success:
                NyxelActivityLog.record("DIAG AirLift write OK (fallback)")
                return nil
            case .failure(let error):
                airliftNote = "AirLift falló: \(error.message)"
                NyxelActivityLog.record("AirLift write falló (\(relPath)): \(error.message); probando escritura directa")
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

        // iOS 27+: worse_query + lectura directa PRIMERO (como build 929 /
        // 3106 que sí inyectan sin pairing). AirLift queda como último recurso
        // sólo si hay pairing cargado. Antes el read exigía AirLift siempre y
        // fallaba con "falta pairing requerido" aunque el swap por worse_query
        // funcione en write; ahora read y write usan la misma ruta.
        if pairingRequired {
            let gRoot = DavizinGrantContainerAccess(container)
            let gDir  = DavizinGrantContainerAccess(parentDir)
            let gFile = DavizinGrantContainerAccess(fullPath)
            defer {
                DavizinReleaseContainerGrant(gFile)
                DavizinReleaseContainerGrant(gDir)
                DavizinReleaseContainerGrant(gRoot)
            }
            NyxelActivityLog.record("DIAG iOS27+ read directo grants=\(gRoot)/\(gDir)/\(gFile) exists=\(FileManager.default.fileExists(atPath: fullPath))")
            do {
                let data = try Data(contentsOf: URL(fileURLWithPath: fullPath))
                NyxelActivityLog.record("DIAG iOS27+ read directo OK bytes=\(data.count)")
                return data
            } catch {
                NyxelActivityLog.record("DIAG iOS27+ read directo falló (\(error.localizedDescription)); probando AirLift")
            }

            // Fallback AirLift sólo si hay pairing.
            if NixelAirLiftFileChannel.isAvailable {
                sendErrorNotification("DIAG", "AirLift read iniciando (fallback)")
                let sem = DispatchSemaphore(value: 0)
                var readResult: Result<Data, NixelAirLiftFileChannel.ChannelError>?
                DispatchQueue.global(qos: .userInitiated).async {
                    readResult = NixelAirLiftFileChannel.read(relativePath: relPath, bundleID: bundleID)
                    sem.signal()
                }
                guard sem.wait(timeout: .now() + 12) == .success else {
                    NyxelActivityLog.record("DIAG AirLift read TIMEOUT tras 12s")
                    onFailure?("AirLift read timeout")
                    return nil
                }
                switch readResult! {
                case .success(let data):
                    NyxelActivityLog.record("DIAG AirLift read OK bytes=\(data.count)")
                    return data
                case .failure(let error):
                    NyxelActivityLog.record("DIAG AirLift read falló: \(error.message)")
                    onFailure?(error.message)
                    return nil
                }
            }

            // Sin AirLift y read directo falló: sigue adelante con destExiste=false
            // para que el flujo de inyección pueda hacer swap limpio igual.
            onFailure?("read directo falló y no hay AirLift; continuando sin original")
            return nil
        }

        if NixelAirLiftFileChannel.isAvailable {
            switch NixelAirLiftFileChannel.read(relativePath: relPath, bundleID: bundleID) {
            case .success(let data):
                return data
            case .failure(let error):
                NyxelActivityLog.record("AirLift read failed, falling back to direct: \(error.message)")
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
        do {
            let data = try Data(contentsOf: URL(fileURLWithPath: fullPath))
            return data
        } catch {
            onFailure?(error.localizedDescription)
            return nil
        }
    }

    /// Indica si el juego está REALMENTE instalado (su contenedor existe). Se usa
    /// para el preflight. Antes bastaba con que AirLift tuviera pairing, lo que hacía
    /// que FF Max saliera "instalado" aunque no lo estuviera: el pairing existe para
    /// el dispositivo, no por juego. Ahora se confirma el contenedor real por
    /// enumeración, cache o InstProxy (todos verifican que el contenedor exista).
    static func canAttemptInjection(for game: DavizinGame) -> Bool {
        let bid = bundleID(for: game)
        if let cached = cachedContainerPath(for: bid), !cached.isEmpty { return true }
        if discoverContainerPath(bid) != nil { return true }
        if isBundleAvailable(for: game) { return true }
        if requiresPairingTransportOnCurrentDevice(), resolveContainerViaAirLift(bundleID: bid) != nil { return true }
        return false
    }

    /// Comprueba si el bundle está instalado y accesible en el sistema verificado.
    /// Primero intenta localizar el contenedor MCM/AirLift; si no se puede
    /// (entitlement ausente, sandbox), usa canOpenURL como fallback.
    static func isBundleAvailable(for game: DavizinGame) -> Bool {
        guard NyxelSupportPolicy.isCurrentSystemSupported else { return false }
        let bid = bundleID(for: game)
        if discoverContainerPath(bid) != nil {
            return true
        }
        var error: NSString?
        if let container = DavizinGetContainerPath(bid, &error),
           FileManager.default.fileExists(atPath: container) {
            return true
        }
        for scheme in game.urlSchemes {
            if UIApplication.shared.canOpenURL(scheme) { return true }
        }
        return false
    }

    /// Ruta del Worker para cada modo y juego (descarga desde KV).
    /// Free Fire MAX usa slots base; Free Fire normal usa el sufijo -ff.
    private static func remoteSlot(for mode: DavizinMode, game: DavizinGame) -> String {
        return game == .freeFire ? mode.id + "-ff" : mode.id
    }

    /// Busca el file ID correcto en la lista de archivos del login.
    /// Busca el file ID del login que corresponde al modo Y al juego.
    /// Para FF Normal prefiere el slot `-ff` (reemplaza la ruta de FF Normal);
    /// para FF Max prefiere el slot base. Devuelve el del otro juego solo como
    /// último respaldo si no hay match exacto.
    private static func fileIDFromCachedFiles(for mode: DavizinMode, game: DavizinGame) -> String? {
        let modeLabel = mode.label.lowercased().trimmingCharacters(in: .whitespaces)
        let modeId = mode.id.lowercased()
        let wantFF = (game == .freeFire)
        let wantAntenna = UserDefaults.standard.bool(forKey: "nyxel_v2_antenna_mode")

        var exactAntenna: String?
        var fallbackAntenna: String?
        var exactFiles: String?
        var fallbackFiles: String?

        for file in KeyValidator.cachedFiles {
            let label = (file.ipa_label ?? "").lowercased().trimmingCharacters(in: .whitespaces)
            let fileId = (file.id ?? "").lowercased()
            let name = (file.name ?? "").lowercased()
            let baseFileId = fileId.hasSuffix("-ff") ? String(fileId.dropLast(3)) : fileId
            let matches = label == modeLabel || label == modeId
                || baseFileId == modeId || fileId == modeId || name == modeId
            guard matches, let fid = file.id, !fid.isEmpty else { continue }
            let isFF = fileId.hasSuffix("-ff")
            let cat = (file.category ?? "").lowercased()
            let isAntenna = (cat == "antenna")
            if isAntenna {
                if isFF == wantFF { if exactAntenna == nil { exactAntenna = fid } }
                else { if fallbackAntenna == nil { fallbackAntenna = fid } }
            } else if cat != "holograms" {
                if isFF == wantFF { if exactFiles == nil { exactFiles = fid } }
                else { if fallbackFiles == nil { fallbackFiles = fid } }
            }
        }
        // Prioridad según toggle:
        // - Antena ON: antena-exacto > files-exacto > antena-fallback > files-fallback
        // - Antena OFF: files-exacto > files-fallback (nunca inyecta antena sin querer)
        if wantAntenna {
            return exactAntenna ?? exactFiles ?? fallbackAntenna ?? fallbackFiles
        }
        return exactFiles ?? fallbackFiles
    }

    /// Genera las variantes de file ID a intentar para la descarga, EN ORDEN.
    /// FF Normal debe pedir `-ff` PRIMERO: si pide el base obtiene el archivo y la
    /// ruta de reemplazo de FF Max, que no existe en el contenedor de FF Normal,
    /// y la lectura del original falla ("Lectura de original fallida").
    private static func downloadCandidates(for mode: DavizinMode, game: DavizinGame) -> [String] {
        var candidates: [String] = []
        let baseId = mode.id
        // Si el matcher del server identificó un archivo específico (por ejemplo
        // la variante con antena cuando el toggle está ON), lo intentamos PRIMERO
        // para que gane sobre el nombre-base, que si no siempre sería el que inyecta.
        if let cached = fileIDFromCachedFiles(for: mode, game: game) {
            candidates.append(cached)
        }
        if game == .freeFire {
            if !candidates.contains(baseId + "-ff") { candidates.append(baseId + "-ff") }
            if !candidates.contains(baseId) { candidates.append(baseId) }
        } else {
            if !candidates.contains(baseId) { candidates.append(baseId) }
        }
        return candidates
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
        for file in KeyValidator.cachedFiles {
            guard let replaces = file.replaces, !replaces.isEmpty else { continue }
            let fileName = (replaces as NSString).lastPathComponent
            guard isSafeAssetFileName(fileName) else { continue }
            let fileId = (file.id ?? "").lowercased()
            let isFFSlot = fileId.hasSuffix("-ff")
            if game == .freeFireMax && !isFFSlot {
                UserDefaults.standard.set(fileName, forKey: "dz_active_dest_max")
            } else if game == .freeFire && isFFSlot {
                UserDefaults.standard.set(fileName, forKey: "dz_active_dest_normal")
            }
        }
    }

    /// Descarga el cache_res del modo desde el Worker. Devuelve el contenido YA DESCIFRADO.
    /// Intenta múltiples IDs de archivo: primero desde la lista del login, luego remoteSlot.
    private static func downloadResource(for mode: DavizinMode, game: DavizinGame, key: String, hwid: String) -> Data? {
        guard !key.isEmpty else {
            sendErrorNotification("Error", "Key vacía — sin autorización")
            return nil
        }
        guard let session = KeyValidator.currentSessionToken, !session.isEmpty else {
            sendErrorNotification("Error", "Sin token de sesión — reloguea")
            return nil
        }

        let candidates = downloadCandidates(for: mode, game: game)
        let gameLabel = game == .freeFire ? "FF" : "FFMax"
        sendErrorNotification("Descargando", "Archivo para \(mode.id) (\(gameLabel)) — \(candidates.count) ruta(s)")

        for fileID in candidates {
            guard let url = URL(string: "\(kFilesBaseURL)\(fileID)") else { continue }

            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue(NyxelStringShield.contentTypeJSON, forHTTPHeaderField: "Content-Type")
            request.setValue(key, forHTTPHeaderField: NyxelStringShield.headerKey)
            request.setValue(hwid, forHTTPHeaderField: NyxelStringShield.headerHWID)
            KeyValidator.applySecurityHeaders(to: &request)
            request.timeoutInterval = 20

            let udid = KeyValidator.getDeviceHWID()
            let body: [String: String] = ["key": key, "udid": udid]
            request.httpBody = try? JSONSerialization.data(withJSONObject: body)

            let semaphore = DispatchSemaphore(value: 0)
            var result: Data?
            var lastError: String?

            let task = NyxelCertPinning.shared.session.dataTask(with: request) { data, response, error in
                defer { semaphore.signal() }
                if let error = error {
                    lastError = "Red: \(error.localizedDescription)"
                    return
                }
                guard let http = response as? HTTPURLResponse else {
                    lastError = "Sin respuesta HTTP"
                    return
                }
                guard http.statusCode == 200 else {
                    let respBody = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                    lastError = "HTTP \(http.statusCode): \(String(respBody.prefix(120)))"
                    return
                }
                guard let data = data, data.count > 28 else {
                    lastError = "Respuesta vacía (\(data?.count ?? 0) bytes)"
                    return
                }

                if let replaceTarget = http.value(forHTTPHeaderField: "x-nyxel-replace-target") {
                    let decoded = replaceTarget.removingPercentEncoding ?? replaceTarget
                    if !decoded.isEmpty {
                        let fileName = (decoded as NSString).lastPathComponent
                        if isSafeAssetFileName(fileName) {
                            let defaultsKey = game == .freeFireMax ? "dz_active_dest_max" : "dz_active_dest_normal"
                            UserDefaults.standard.set(fileName, forKey: defaultsKey)
                        }
                    }
                }

                if let plain = decrypt(data, session: session), isUnityFS(plain) {
                    result = plain
                } else if isUnityFS(data) {
                    result = data
                } else {
                    lastError = "Archivo descargado no válido (no es UnityFS, \(data.count) bytes)"
                }
            }
            task.resume()
            _ = semaphore.wait(timeout: .now() + 22)

            if let result = result {
                sendErrorNotification("OK", "Descargado vía /files/\(fileID) (\(result.count) bytes)")
                return result
            }
            sendErrorNotification("Descargando", "Ruta /files/\(fileID) falló: \(lastError ?? "timeout")")
        }

        sendErrorNotification("Error", "Ninguna ruta de descarga funcionó para \(mode.id)")
        return nil
    }

    static func checkIsInjected(bundleID: String) -> Bool {
        let container: String
        if let discovered = discoverContainerPath(bundleID) {
            container = discovered
        } else {
            var err: NSString?
            guard let mcm = DavizinGetContainerPath(bundleID, &err) else { return false }
            container = mcm
        }
        return FileManager.default.fileExists(atPath: container + "/" + kBaseFolder)
    }

	static func inject(game: DavizinGame, mode: DavizinMode, key: String, hwid: String) -> InjectorResult {
		defer { NyxelActivityLog.record("inject() completó (defer)") }

		DavizinMCMResetDiagnostic()
		NyxelActivityLog.record("inject() iniciando")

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
            // iOS 27+: cache → Discovery (rápido) → MCM corto 3s.
            // NO usar AirLift InstProxy aquí: abre un túnel que al cerrarse
            // deja el dispositivo sin aceptar otro túnel inmediatamente,
            // causando timeout en la lectura posterior. Si ninguno de estos
            // métodos rápidos resuelve el container, se usa el placeholder
            // AIRLIFT-TRANSPORT y la lectura abre su propio túnel (build929).
            if let cached = Self.cachedContainerPath(for: bundleID) {
                resolvedContainer = cached
                NyxelActivityLog.record("DIAG container from cache: \(cached)")
            }
            if resolvedContainer == nil, let discovered = Self.discoverContainerPath(bundleID) {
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
        } else {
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

        sendErrorNotification("Sincronizando", "Configuración remota")
        Self.refreshDestinationFileName(for: game, key: key, hwid: hwid)
        sendErrorNotification("OK", "Configuración sincronizada")

        sendErrorNotification("Descargando", "Configuración del modo")
        guard let finalData = downloadResource(for: mode, game: game, key: key, hwid: hwid) else {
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
        NyxelLogStore.shared.append(.info, "Ruta destino [\(mode.id)] = \(activeRel)")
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
        } else {
            if let legacyBackup = readFromContainer(relPath: backupRel, container: container, bundleID: bundleID), !legacyBackup.isEmpty {
                originalData = legacyBackup
                NyxelActivityLog.record("Respaldo anterior encontrado; se migrará")
            } else {
                originalData = readFromContainer(
                    relPath: activeRel,
                    container: container,
                    bundleID: bundleID,
                    onFailure: { originalReadFailure = $0 }
                )
            }
        }

        // Anti-envenenamiento del respaldo: si lo que leímos como "original" es
        // byte-idéntico a lo que vamos a inyectar, el slot YA contenía nuestra
        // inyección de una sesión previa SIN LIMPIAR. Guardarlo como respaldo
        // haría que LIMPIAR reescriba ese mismo contenido y PAREZCA que "no
        // limpia" (justo el síntoma del holograma). En ese caso descartamos el
        // falso original y, si no hay respaldo prístino, tratamos el slot como
        // "sin original" para que LIMPIAR BORRE el archivo inyectado.
        // En un juego recién instalado esto nunca se dispara (el original real
        // difiere del asset inyectado), así que es seguro.
        var forceMissing = false
        if let od = originalData, od == finalData {
            NyxelLogStore.shared.append(.warn, "Respaldo [\(mode.id)] · el 'original' leído es idéntico al inyectado → descartado para no envenenar la limpieza (\(od.count) B)")
            NyxelActivityLog.record("Anti-poison: original==inyectado en \(activeRel); se descarta como respaldo")
            originalData = nil
            forceMissing = true
            if fm.fileExists(atPath: backupURL.path) { try? fm.removeItem(at: backupURL) }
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
            NyxelLogStore.shared.append(.info, "Respaldo [\(mode.id)] guardado · \(original.count) B · \(activeRel)")
            NyxelActivityLog.record("Respaldo de seguridad guardado (\(original.count) bytes)")
        } else if forceMissing || !fm.fileExists(atPath: destPath) {
            // Sin original en el juego y sin dest: es un slot vacío, se inyecta
            // sin respaldo. Vale para iOS 27+ (build 929 hacía esto mismo cuando
            // worse_query no devolvía datos).
            let detail = forceMissing ? "respaldo envenenado descartado" : (originalReadFailure ?? "sin detalle")
            NyxelLogStore.shared.append(.warn, "Respaldo [\(mode.id)] · sin original prístino (\(detail)) → LIMPIAR borrará el archivo")
            NyxelActivityLog.record("DIAG sin original legible (motivo=\(detail)) — inyectando sin respaldo (clean borrará)")
            originalWasMissing = true
        } else {
            sendErrorNotification("Error", "Original no legible")
            return InjectorResult(success: false, message: "No se pudo leer el archivo original del juego.")
        }
        sendErrorNotification("OK", "Respaldo verificado")

        UserDefaults.standard.set(activeRel, forKey: activePathKey(for: game))
        UserDefaults.standard.set(originalWasMissing, forKey: originalMissingKey(for: game))
        UserDefaults.standard.set(false, forKey: restoreCompletedKey(for: game))
        // Deja constancia de ESTE archivo para que LIMPIAR lo restaure aunque
        // luego se inyecte otro (p. ej. el holograma como segundo pase).
        recordInjected(rel: activeRel, missing: originalWasMissing, for: game)
        NyxelCleanupFlow.markInjectionWriteStarted(for: game)

        NyxelActivityLog.record("Aplicando configuración...")
        if let error = writeToContainer(finalData, relPath: activeRel, container: container, bundleID: bundleID) {
            sendErrorNotification("Error", "Escritura fallida")
            NyxelLogStore.shared.append(.error, "Write [\(mode.id)] FAIL en \(activeRel)")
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
        let anyGrant = [rootGrant, parentGrant, fileGrant].contains(where: { $0 >= 0 })
        if NyxelDeviceInfo.versionTuple.major >= 26 && !anyGrant {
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

    static func uninject(game: DavizinGame) -> InjectorResult {
        let fm = FileManager.default
        let bundleID = bundleID(for: game)

        var mcmErr: String?
        let container: String
        if requiresPairingTransportOnCurrentDevice() {
            // Misma cadena que inject(): cache (path real de la inyección) → Discovery
            // → MCM corto → AirLift InstProxy. Así LIMPIAR opera sobre el contenedor real.
            var resolved: String?
            if let cached = Self.cachedContainerPath(for: bundleID) {
                resolved = cached
                NyxelActivityLog.record("uninject: container from cache: \(cached)")
            }
            if resolved == nil, let discovered = Self.discoverContainerPath(bundleID) {
                resolved = discovered
                Self.cacheContainerPath(discovered, for: bundleID)
                NyxelActivityLog.record("uninject: Discovery directo")
            }
            if resolved == nil, let short = Self.getContainerPathWithTimeout(bundleID: bundleID, timeout: 3, error: &mcmErr) {
                resolved = short
                Self.cacheContainerPath(short, for: bundleID)
                NyxelActivityLog.record("uninject: MCM 3s")
            }
            if resolved == nil, let airLift = Self.resolveContainerViaAirLift(bundleID: bundleID) {
                resolved = airLift
                Self.cacheContainerPath(airLift, for: bundleID)
                NyxelActivityLog.record("uninject: AirLift InstProxy")
            }
            if let c = resolved {
                container = c
            } else if NixelAirLiftFileChannel.isAvailable {
                container = "/private/var/containers/Bundle/Application/AIRLIFT-TRANSPORT"
                NyxelActivityLog.record("uninject: canal alternativo")
            } else {
                return InjectorResult(success: false,
                    message: "No se encontró el contenedor del juego. Verifica que esté instalado.")
            }
        } else if let mcmContainer = Self.getContainerPathWithTimeout(bundleID: bundleID, timeout: 25, error: &mcmErr) {
            container = mcmContainer
        } else {
            return InjectorResult(success: false,
                message: "No se pudo acceder al juego. Verifica que esté instalado.")
        }

        // Restaura TODOS los archivos que esta IPA inyectó para este juego
        // (modo + holograma + lo que quedara de sesiones no limpiadas). Antes
        // solo se seguía una ruta (activePathKey), por eso el holograma —un
        // SEGUNDO archivo— quedaba puesto aunque dijera "sesión limpia".
        var targets = loadInjectedList(for: game)
        if let legacyActive = UserDefaults.standard.string(forKey: activePathKey(for: game)).flatMap({ isSafeRelativePath($0) ? $0 : nil }),
           !targets.contains(where: { $0.rel == legacyActive }) {
            targets.append(InjectedEntry(rel: legacyActive, missing: UserDefaults.standard.bool(forKey: originalMissingKey(for: game))))
        }
        if targets.isEmpty {
            targets = [InjectedEntry(rel: legacyDestPathRel(for: game), missing: UserDefaults.standard.bool(forKey: originalMissingKey(for: game)))]
        }

        // Log VISIBLE de qué va a limpiar, para diagnóstico: aquí se ve si el
        // holograma (shaders.*) está siendo rastreado junto con el modo.
        NyxelLogStore.shared.append(.info, "LIMPIAR · \(targets.count) objetivo(s): " + targets.map { ($0.rel as NSString).lastPathComponent }.joined(separator: ", "))

        var remaining: [InjectedEntry] = []
        var firstError: String?
        for t in targets {
            let short = (t.rel as NSString).lastPathComponent
            let r = Self.restoreOne(game: game, rel: t.rel, assumeMissing: t.missing, container: container, bundleID: bundleID, fm: fm)
            if r.ok {
                NyxelLogStore.shared.append(.info, "LIMPIAR · ✓ \(short) — \(r.message)")
                NyxelActivityLog.record("Limpieza: restaurado \(t.rel) — \(r.message)")
            } else {
                remaining.append(t)
                if firstError == nil { firstError = r.message }
                NyxelLogStore.shared.append(.error, "LIMPIAR · ✗ \(short) — \(r.message)")
                NyxelActivityLog.record("Limpieza: falló \(t.rel) — \(r.message)")
            }
        }

        if remaining.isEmpty {
            saveInjectedList([], for: game)
            UserDefaults.standard.set(true, forKey: restoreCompletedKey(for: game))
            UserDefaults.standard.set(false, forKey: originalMissingKey(for: game))
            NyxelActivityLog.record("Limpieza completa: \(targets.count) archivo(s)")
            return InjectorResult(success: true, message: "Sesión limpia. Puedes volver a abrir el juego.")
        }
        saveInjectedList(remaining, for: game)
        return InjectorResult(success: false,
            message: firstError ?? "No se encontró un respaldo para restaurar. Reinstala el juego si es necesario.")
    }

    /// Restaura UN archivo inyectado a su original (o lo borra si el original
    /// faltaba). Núcleo reutilizable por uninject() para cada ruta de la sesión
    /// (modo y holograma tienen rutas distintas, cada una con su respaldo).
    private static func restoreOne(game: DavizinGame, rel: String, assumeMissing: Bool, container: String, bundleID: String, fm: FileManager) -> (ok: Bool, message: String) {
        let destPath = container + "/" + rel
        let backupRel = disguisedBackupPath(for: rel)
        let backupURL: URL
        do {
            backupURL = try localRestoreBackupURL(for: game, relativePath: rel)
        } catch {
            return (false, "No se pudo acceder al respaldo de seguridad.")
        }

        var backupData: Data?
        var cameFromLegacyRemoteBackup = false
        if fm.fileExists(atPath: backupURL.path) {
            guard let localData = try? Data(contentsOf: backupURL), !localData.isEmpty else {
                return (false, "El respaldo está dañado o vacío. Reinstala el juego para restaurar.")
            }
            backupData = localData
        } else if let legacyData = readFromContainer(relPath: backupRel, container: container, bundleID: bundleID), !legacyData.isEmpty {
            do {
                try saveLocalRestoreBackup(legacyData, to: backupURL)
                backupData = legacyData
                cameFromLegacyRemoteBackup = true
                NyxelActivityLog.record("Respaldo heredado migrado antes de restaurar (\(rel))")
            } catch {
                return (false, "No se pudo preparar el respaldo para restaurar.")
            }
        }

        if let original = backupData {
            if writeToContainer(original, relPath: rel, container: container, bundleID: bundleID) != nil {
                return (false, "No se pudo restaurar el archivo original. Intenta limpiar de nuevo.")
            }
            guard let restored = readFromContainer(relPath: rel, container: container, bundleID: bundleID), restored == original else {
                return (false, "La restauración no se pudo verificar. El respaldo se conserva; intenta limpiar de nuevo.")
            }
            UserDefaults.standard.set(restoreDigest(original), forKey: restoreDigestKey(for: game))
            do {
                try fm.removeItem(at: backupURL)
            } catch {
                return (false, "Archivo restaurado, pero no se pudo completar la limpieza del respaldo.")
            }
            if cameFromLegacyRemoteBackup {
                _ = removeLegacyRemoteBackupIfAccessible(container: container, relativePath: backupRel)
            }
            return (true, "restaurado de respaldo (\(original.count) B)")
        }

        // Sin respaldo: si el original faltaba (slot fresco), basta con borrar
        // el archivo que agregamos.
        if assumeMissing {
            let parentPath = (destPath as NSString).deletingLastPathComponent
            let rootGrant = DavizinGrantContainerAccess(container)
            let parentGrant = DavizinGrantContainerAccess(parentPath)
            let fileGrant = DavizinGrantContainerAccess(destPath)
            defer {
                DavizinReleaseContainerGrant(fileGrant)
                DavizinReleaseContainerGrant(parentGrant)
                DavizinReleaseContainerGrant(rootGrant)
            }
            let anyGrant = [rootGrant, parentGrant, fileGrant].contains(where: { $0 >= 0 })
            if NyxelDeviceInfo.versionTuple.major >= 26 && !anyGrant {
                return (false, "No se pudo acceder al juego para completar la limpieza.")
            }
            let existedBefore = fm.fileExists(atPath: destPath)
            do {
                if existedBefore { try fm.removeItem(atPath: destPath) }
                guard !fm.fileExists(atPath: destPath) else {
                    return (false, "No se pudo completar la limpieza. Intenta de nuevo.")
                }
                return (true, existedBefore ? "borrado (sin respaldo prístino)" : "ya ausente")
            } catch {
                return (false, "No se pudo completar la limpieza. Intenta de nuevo.")
            }
        }

        // Sin respaldo y el original no faltaba: si ya no hay archivo, está
        // limpio; si el digest coincide con el de "ya restaurado", también.
        if !fm.fileExists(atPath: destPath) { return (true, "ya ausente") }
        if UserDefaults.standard.bool(forKey: restoreCompletedKey(for: game)),
           let expectedDigest = UserDefaults.standard.string(forKey: restoreDigestKey(for: game)),
           let current = readFromContainer(relPath: rel, container: container, bundleID: bundleID),
           restoreDigest(current) == expectedDigest {
            return (true, "ya limpio (digest coincide)")
        }
        // Archivo presente, sin respaldo y sin prueba de que sea el original:
        // NO podemos afirmar que quedó limpio. Se reporta fallo para que el
        // usuario lo sepa (antes esto podía quedar silencioso).
        return (false, "sin respaldo y el archivo sigue presente — no se pudo limpiar (\((rel as NSString).lastPathComponent))")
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
		return discoverContainerPath(bundleID) != nil
	}

	private static var containerCache: [String: String] = [:]

	private static func discoverContainerPath(_ bundleID: String) -> String? {
		if let cached = containerCache[bundleID] {
			NyxelActivityLog.record("DIAG container from cache: \(cached)")
			return cached
		}
		let appDataRoot = "/var/mobile/Containers/Data/Application"

		// Grant unificado: DavizinGrantContainerAccess internamente intenta
		// WQ-SYM / worse_query / bad_query (build 929 DavizinMCM.m).
		let bqRoot = DavizinGrantContainerAccess(appDataRoot)
		defer {
			DavizinReleaseContainerGrant(bqRoot)
		}

		guard let containers = try? FileManager.default.contentsOfDirectory(atPath: appDataRoot) else {
			NyxelActivityLog.record("DIAG Discovery: no se pudo enumerar \(appDataRoot) bq=\(bqRoot)")
			return nil
		}
		NyxelActivityLog.record("DIAG Discovery: enumerados \(containers.count) containers bq=\(bqRoot)")
		for containerDir in containers {
			let containerPath = "\(appDataRoot)/\(containerDir)"
			let bqHandle = DavizinGrantContainerAccess(containerPath)
			let metadataPath = "\(containerPath)/.com.apple.mobile_container_manager.metadata.plist"
			if let metadata = NSDictionary(contentsOfFile: metadataPath),
			   let bid = metadata["MCMMetadataIdentifier"] as? String,
			   bid == bundleID {
				DavizinReleaseContainerGrant(bqHandle)
				containerCache[bundleID] = containerPath
				NyxelActivityLog.record("DIAG container via Discovery: \(containerPath)")
				return containerPath
			}
			DavizinReleaseContainerGrant(bqHandle)
		}
		NyxelActivityLog.record("DIAG Discovery: bundleID \(bundleID) no encontrado en \(containers.count) containers")
		return nil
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
