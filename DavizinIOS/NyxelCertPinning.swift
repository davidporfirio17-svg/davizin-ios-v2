import Foundation
import Security
import CryptoKit

/// Pinning de clave pública (SPKI) contra la cadena TLS de Cloudflare.
///
/// Antes esta clase solo hacía `SecTrustEvaluateWithError`, es decir, exactamente
/// lo que iOS hace por defecto: cualquier CA de confianza del sistema (incluida
/// una CA de Burp/Proxyman instalada por el atacante) pasaba. Ahora, además de
/// la validación del sistema, se compara el SHA-256 de la clave pública de cada
/// certificado de la cadena contra una lista de pines conocidos.
///
/// Dos modos:
///   - **Medición** (`pinnedKeySHA256` vacío): registra en el log los pines reales
///     que presenta el servidor y NO bloquea. Sirve para capturar el pin genuino
///     desde un iPhone real (el proxy de egress de desarrollo no deja verlo).
///   - **Enforce** (`pinnedKeySHA256` con valores): exige que al menos un cert de
///     la cadena tenga su clave pública en la lista; si no, corta la conexión.
final class NyxelCertPinning: NSObject, URLSessionDelegate {
    static let shared = NyxelCertPinning()

    /// Pines SPKI (SHA-256 de la clave pública, en base64). Vacío = modo medición.
    /// Se rellena con el/los pin(es) de la cadena Cloudflare (preferir el
    /// intermedio, que es estable por años) una vez capturados en dispositivo.
    private static let pinnedKeySHA256: Set<String> = [
        // "<base64 del intermedio Cloudflare>",
    ]

    private static let pinnedDomains: Set<String> = {
        var d = Set<String>()
        d.insert(NyxelStringShield.workerHostDZ)
        d.insert(NyxelStringShield.workerHostHolograma)
        return d
    }()

    lazy var session: URLSession = {
        URLSession(configuration: .ephemeral, delegate: self, delegateQueue: nil)
    }()

    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let serverTrust = challenge.protectionSpace.serverTrust,
              Self.pinnedDomains.contains(challenge.protectionSpace.host) else {
            completionHandler(.performDefaultHandling, nil)
            return
        }

        // 1. Validación de confianza del sistema (cadena hasta raíz confiable).
        var error: CFError?
        let systemTrusts = SecTrustEvaluateWithError(serverTrust, &error)
        guard systemTrusts else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }

        // 2. SPKI pinning sobre la cadena presentada.
        let presented = Self.chainPublicKeyHashes(serverTrust)

        if Self.pinnedKeySHA256.isEmpty {
            // Modo medición: registra los pines reales y deja pasar.
            for (i, h) in presented.enumerated() {
                NyxelActivityLog.record("PIN[\(i)] \(h)")
            }
            completionHandler(.useCredential, URLCredential(trust: serverTrust))
            return
        }

        // Modo enforce: al menos uno debe coincidir.
        if presented.contains(where: { Self.pinnedKeySHA256.contains($0) }) {
            completionHandler(.useCredential, URLCredential(trust: serverTrust))
        } else {
            NyxelRuntimeState.shared.markTampered(code: "PIN-001")
            completionHandler(.cancelAuthenticationChallenge, nil)
        }
    }

    /// SHA-256 (base64) de la clave pública de cada certificado de la cadena.
    private static func chainPublicKeyHashes(_ trust: SecTrust) -> [String] {
        var out: [String] = []
        let certs: [SecCertificate]
        if #available(iOS 15.0, *) {
            certs = (SecTrustCopyCertificateChain(trust) as? [SecCertificate]) ?? []
        } else {
            var legacy: [SecCertificate] = []
            let count = SecTrustGetCertificateCount(trust)
            for i in 0..<count {
                if let c = SecTrustGetCertificateAtIndex(trust, i) { legacy.append(c) }
            }
            certs = legacy
        }
        for cert in certs {
            guard let key = SecCertificateCopyKey(cert),
                  let der = SecKeyCopyExternalRepresentation(key, nil) as Data? else { continue }
            let digest = SHA256.hash(data: der)
            out.append(Data(digest).base64EncodedString())
        }
        return out
    }
}
