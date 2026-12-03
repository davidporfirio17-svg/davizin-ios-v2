import Foundation
import SceneKit
import UIKit

/// Fachada Swift del motor de clonado 3D portado desde Kernal 27545.89.18.
///
/// Flujo express:
/// ```swift
/// let view = FFCharacter3DView(frame: .zero)
/// parentView.addSubview(view)
///
/// let ctrl = FFCharacterController()
/// ctrl.targetView = view
/// ctrl.urlForUIDAndSHA = { uid, sha in
///     URL(string: "https://tu-backend.example/v1/characters/\(sha.prefix(32))/model.glb")
/// }
/// ctrl.progress = { stage, msg in
///     print("stage=\(stage.rawValue) msg=\(msg ?? "-")")
/// }
/// ctrl.loadUID("1145001431", withSHA256: "ab33c817ce580e68a0897dd15f66876f5b169d5d0dec2dc8e6be87b471c6198b")
/// ```
///
/// Si ya tienes los bytes del GLB en tu bolsillo (por ejemplo desde bundle o
/// desde una ruta propia), salta el controller y usa el motor directo:
/// ```swift
/// guard let node = FFModelEngine.parseNode(from: glbData) else { return }
/// FFModelEngine.install(node, into: view)
/// FFModelEngine.cache.store(glbData, forUID: "1145001431")
/// ```
public enum FFModelEngine {

    // MARK: - Parser

    /// Parsea bytes GLB a SCNNode, o nil si fuera del subset válido.
    public static func parseNode(from data: Data) -> SCNNode? {
        return FFGLBParseNode(data)
    }

    // MARK: - Instalador

    /// Instala el nodo en una `FFCharacter3DView` (o cualquier UIView que exponga
    /// `characterRootNode` y `scnView` por KVC).
    @discardableResult
    public static func install(_ node: SCNNode,
                               into view: UIView,
                               config: FFInstallerConfig = FFInstallerConfigDefault()) -> Bool {
        return FFInstallNativeModel(node, view, config)
    }

    // MARK: - Validadores

    public static func isValidUID(_ uid: String) -> Bool { FFValidUID(uid) }
    public static func isValidSHA256Hex(_ hex: String) -> Bool { FFValidSHA256Hex(hex) }
    public static func sha256Hex(of data: Data) -> String? { FFSHA256HexOfData(data) }

    /// Valida un manifest {pieces, url, sha256} que viene del backend.
    /// - Parameter urlPathPattern: regex opcional; por defecto usa el del
    ///   backend Kernal (`^/v1/characters/[A-Za-z0-9_-]{32}/model\.glb$`).
    public static func isValidManifest(_ manifest: [AnyHashable: Any],
                                       urlPathPattern: String? = nil) -> Bool {
        return FFValidModelManifest(manifest as [AnyHashable: Any] as NSDictionary as? [AnyHashable: Any] as? NSDictionary,
                                    urlPathPattern)
    }

    // MARK: - Caché compartido

    public static var cache: FFModelCache { FFModelCache.shared() }

    // MARK: - Downloader compartido

    public static var downloader: FFModelDownloader { FFModelDownloader.shared() }

    // MARK: - Provider local (modo offline, sin red)

    public static var localProvider: FFLocalModelProvider { FFLocalModelProvider.shared() }

    /// Instala en `view` el modelo local del UID (bundle o Documents), sin red.
    /// - Returns: true si encontró GLB local y lo instaló.
    @discardableResult
    public static func installLocal(uid: String, into view: UIView) -> Bool {
        guard FFValidUID(uid),
              let data = FFLocalModelProvider.shared().modelData(forUID: uid),
              let node = FFGLBParseNode(data) else { return false }
        return FFInstallNativeModel(node, view, FFInstallerConfigDefault())
    }
}

// MARK: - Extensiones Swift-friendly del caché

public extension FFModelCache {
    /// Variante Swift de `-modelDataForUID:sha256:`.
    func model(forUID uid: String) -> (data: Data, sha256: String)? {
        var sha: NSString?
        let data = self.modelData(forUID: uid, sha256: &sha)
        guard let data = data, let sha = sha as String? else { return nil }
        return (data, sha)
    }

    /// Variante Swift de `-storeModelData:forUID:`.
    @discardableResult
    func store(_ data: Data, forUID uid: String) -> Bool {
        return self.storeModelData(data, forUID: uid)
    }
}

// MARK: - Nombre más natural para FFCharacterLoadStage en Swift

public extension FFCharacterLoadStage {
    var debugName: String {
        switch self {
        case .idle:         return "idle"
        case .cacheHit:     return "cacheHit"
        case .downloading:  return "downloading"
        case .installing:   return "installing"
        case .success:      return "success"
        case .error:        return "error"
        case .retrying:     return "retrying"
        @unknown default:   return "unknown"
        }
    }
}
