import Foundation
import SceneKit
import UIKit

/// Fachada Swift del motor de clonado de modelos FF portado desde Kernal r28.
///
/// Flujo tipico:
/// ```swift
/// // 1. tengo los bytes GLB (desde red, bundle o cache)
/// if let node = FFModelEngine.parseNode(from: glbData) {
///     // 2. instalo en mi Character3DView
///     var cfg = FFInstallerConfigDefault()
///     cfg.baseHeight = 2.43489 // altura objetivo
///     _ = FFInstallNativeModel(node, targetView, cfg)
/// }
/// // 3. opcional: guardar en cache por UID
/// FFModelEngine.cache.store(glbData, forUID: "1145001431")
/// ```
///
/// El parser rechaza cualquier GLB fuera del subset estricto (unico buffer,
/// indices UINT16, POSITION VEC3f32, TEXCOORD_0 VEC2f32, 1 primitiva por mesh,
/// hasta 300k triangulos). Un GLB invalido devuelve nil y *no* toca la vista.
public enum FFModelEngine {

    /// Parsea bytes GLB a SCNNode listo para instalar, o nil si invalido.
    public static func parseNode(from data: Data) -> SCNNode? {
        return FFGLBParseNode(data)
    }

    /// Cache en memoria (32 MB NSCache) + disco (ApplicationSupport/FFModelCache/).
    public static var cache: FFModelCache { FFModelCache.shared() }

    /// Instala un nodo en una UIView que expone `characterRootNode` y `scnView`
    /// por KVC. Devuelve false si la vista no esta en pantalla, el nodo esta
    /// vacio, o el bounding box es patologico.
    @discardableResult
    public static func install(_ node: SCNNode,
                               into view: UIView,
                               config: FFInstallerConfig = FFInstallerConfigDefault()) -> Bool {
        return FFInstallNativeModel(node, view, config)
    }
}

public extension FFModelCache {
    /// Variante Swift de `-modelDataForUID:sha256:`. Devuelve (data, sha) o nil.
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
