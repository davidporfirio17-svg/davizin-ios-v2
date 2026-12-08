import Foundation
import CryptoKit

/// Firma HMAC de peticiones sensibles al Worker.
///
/// Objetivo anti-clonado: que no baste con capturar el tráfico y repetirlo con
/// `curl`. Cada POST crítico lleva tres cabeceras:
///   - `X-Nyx-Ts`    timestamp en segundos (ventana de validez ±120s).
///   - `X-Nyx-Nonce` valor aleatorio de un solo uso (el Worker lo quema).
///   - `X-Nyx-Sig`   HMAC-SHA256 hex sobre `ts.nonce.METHOD.path.sha256(body)`.
///
/// La clave efectiva se deriva por instalación:
///   `key = HMAC(secretoApp, installation_id)`
/// de modo que una firma capturada solo sirve para esa instalación y, además,
/// solo durante la ventana de tiempo y una única vez (nonce).
///
/// Limitación honesta: el secreto de app vive en el binario (ofuscado). Quien
/// haga ingeniería inversa puede extraerlo. Esto sube el costo de ataque de
/// "capturar y repetir" a "reversear la IPA", que es el objetivo realista de
/// una defensa del lado del cliente.
enum NyxelRequestSigner {

    private static var appSecret: SymmetricKey {
        let hex = NyxelStringShield.requestSigningSecretHex
        return SymmetricKey(data: dataFromHex(hex))
    }

    private static func derivedKey(installationID: String) -> SymmetricKey {
        let mac = HMAC<SHA256>.authenticationCode(
            for: Data(installationID.utf8),
            using: appSecret
        )
        return SymmetricKey(data: Data(mac))
    }

    /// Firma la petición en sitio: calcula y agrega las cabeceras sobre el
    /// `httpBody` ya asignado. `path` debe ser la ruta exacta (ej. `/api/v1/login`).
    static func sign(_ request: inout URLRequest, path: String, installationID: String) {
        let method = (request.httpMethod ?? "POST").uppercased()
        let body = request.httpBody ?? Data()
        let bodyHash = SHA256.hash(data: body).map { String(format: "%02x", $0) }.joined()

        let ts = String(Int(Date().timeIntervalSince1970))
        let nonce = randomNonce()
        let canonical = "\(ts).\(nonce).\(method).\(path).\(bodyHash)"

        let sig = HMAC<SHA256>.authenticationCode(
            for: Data(canonical.utf8),
            using: derivedKey(installationID: installationID)
        ).map { String(format: "%02x", $0) }.joined()

        request.setValue(ts, forHTTPHeaderField: NyxelStringShield.headerSigTs)
        request.setValue(nonce, forHTTPHeaderField: NyxelStringShield.headerSigNonce)
        request.setValue(sig, forHTTPHeaderField: NyxelStringShield.headerSigValue)
    }

    // MARK: - Helpers

    private static func randomNonce() -> String {
        var bytes = [UInt8](repeating: 0, count: 16)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    private static func dataFromHex(_ hex: String) -> Data {
        var data = Data(capacity: hex.count / 2)
        var idx = hex.startIndex
        while idx < hex.endIndex {
            let next = hex.index(idx, offsetBy: 2, limitedBy: hex.endIndex) ?? hex.endIndex
            if let b = UInt8(hex[idx..<next], radix: 16) { data.append(b) }
            idx = next
        }
        return data
    }
}
