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

    /// Pines (SHA-256 en base64 de la clave pública tal como la calcula ESTA app:
    /// `SHA256(SecKeyCopyExternalRepresentation)`, que es la clave cruda, NO el
    /// SubjectPublicKeyInfo DER). Por eso el valor hay que capturarlo del log
    /// `PIN[...]` que esta misma app imprime en modo medición — NO con openssl
    /// `x509 -pubkey | ... | sha256` (eso da el hash SPKI y NO coincidiría).
    /// Vacío = modo medición (no bloquea). Preferir el pin del intermedio
    /// Cloudflare, estable por años.
    private static let pinnedKeySHA256: Set<String> = [
        // Capturados en modo medición desde un iPhone real contra la cadena TLS
        // real de Cloudflare para nyxel-keys.nyxelproyect.workers.dev y
        // nyxel-holograma.nyxelproyect.workers.dev. Verificados en dos logins
        // distintos (mismas firmas → estables → no son un cert transitorio).
        //
        // La lógica es OR: basta que UN pin de la cadena coincida para pasar.
        // Por eso incluir los 4 da defensa en profundidad sin fragilidad:
        //   - PIN[0] leaf (lo rota Cloudflare ~90 días) → si rota solo este,
        //     los otros 3 cubren hasta la próxima IPA.
        //   - PIN[1], PIN[2] intermedios de Cloudflare → estables por años.
        //   - PIN[3] root → prácticamente inmutable.
        "XynykfxNoJ/FvwP7ZLS77KdYPK+dr/UtNyNCSRS4NoY=",
        "uyDKRwv+1+Wc+Y8JKqOMN0WxvNj9IlqQC/Uod0hnKTs=",
        "o8gmWo6hTNA1Y/ybI8g6rlbzT1YElMY4ivrLbjg5fyE=",
        "+QHt0j1IgBr88CsiSG197KRsbAlprQDohcvoe1Za45Y=",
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
