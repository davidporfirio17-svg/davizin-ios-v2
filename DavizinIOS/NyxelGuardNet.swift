import Foundation
import UIKit

/// Defensa de red continua:
///  - **Heartbeat**: re-valida la sesión con el Worker cada pocos segundos. Si el
///    Worker responde `revoke:true` (key vencida/pausada/borrada, UDID bloqueado,
///    spoof de binding), cierra la sesión en caliente. Matar el heartbeat no
///    ayuda al atacante: sin red tampoco bajan los files de inyección.
///  - **Reporte de tamper**: cuando la detección local ve Frida/debugger/hook,
///    avisa al Worker (solo el código) y éste bloquea ese UDID del lado servidor.
///    Convierte una detección local (evitable con parcheo) en un baneo remoto.
final class NyxelGuardNet {
    static let shared = NyxelGuardNet()
    private init() {}

    private var timer: DispatchSourceTimer?
    private var reportedCodes = Set<String>()
    private let lock = NSLock()
    private var currentKey: String = ""

    /// Se invoca en el hilo principal cuando el Worker revoca la sesión.
    var onRevoke: ((String) -> Void)?

    // MARK: - Heartbeat

    func start(key: String, interval: TimeInterval = 45) {
        stop()
        lock.lock(); reportedCodes.removeAll(); lock.unlock()
        currentKey = key
        let t = DispatchSource.makeTimerSource(queue: DispatchQueue.global(qos: .utility))
        t.schedule(deadline: .now() + interval, repeating: interval, leeway: .seconds(5))
        t.setEventHandler { [weak self] in self?.beat() }
        timer = t
        t.resume()
    }

    func stop() {
        timer?.cancel()
        timer = nil
        currentKey = ""
    }

    private func beat() {
        let key = currentKey
        guard !key.isEmpty else { return }
        let body: [String: Any] = [
            "key": key,
            "udid": KeyValidator.getUDID(),
            "hwid": KeyValidator.getDeviceHWID(),
            "installation_id": KeyValidator.getInstallationID()
        ]
        guard let req = signedRequest(path: NyxelStringShield.pathHeartbeat, body: body) else { return }
        NyxelCertPinning.shared.session.dataTask(with: req) { [weak self] data, _, _ in
            guard let self, let data else { return }
            guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
            // Renueva el token de sesión corto para que /files siga autorizado.
            if let tok = obj["session_token"] as? String { KeyValidator.updateSessionToken(tok) }
            // Pausa (mantenimiento): no revoca, solo no hace nada este ciclo.
            if obj["pause"] as? Bool == true { return }
            if obj["revoke"] as? Bool == true {
                let reason = (obj["reason"] as? String) ?? "revoked"
                NyxelActivityLog.record("GuardNet: sesión revocada por worker — \(reason)")
                DispatchQueue.main.async { self.onRevoke?(reason) }
            }
        }.resume()
    }

    // MARK: - Reporte de tamper

    func reportTamper(code: String, key: String = "") {
        lock.lock()
        let firstTime = reportedCodes.insert(code).inserted
        let k = key.isEmpty ? currentKey : key
        lock.unlock()
        guard firstTime else { return } // una sola vez por código por sesión

        let body: [String: Any] = [
            "key": k,
            "udid": KeyValidator.getUDID(),
            "hwid": KeyValidator.getDeviceHWID(),
            "code": code,
            "installation_id": KeyValidator.getInstallationID()
        ]
        guard let req = signedRequest(path: NyxelStringShield.pathReport, body: body) else { return }
        NyxelCertPinning.shared.session.dataTask(with: req) { _, _, _ in }.resume()
    }

    // MARK: - Helper

    private func signedRequest(path: String, body: [String: Any]) -> URLRequest? {
        guard let url = NyxelStringShield.workerURL(NyxelStringShield.workerHostDZ, path: path) else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue(NyxelStringShield.contentTypeJSON, forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 12
        KeyValidator.applySecurityHeaders(to: &request)
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        NyxelRequestSigner.sign(&request, path: path, installationID: KeyValidator.getInstallationID())
        return request
    }
}
