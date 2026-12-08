import SwiftUI
import WebKit
import UIKit

// Hero3DWebView — monta `rouk3d.html` (el visor 3D del Kernal: THREE.js + GLB)
// dentro de un WKWebView transparente. Protocolo con el HTML:
//
//   JS -> iOS:
//     window.webkit.messageHandlers.nyxel.postMessage({ t:'loadModel', name:'rouk'|'sakura'|'hiphop' })
//     window.webkit.messageHandlers.nyxel.postMessage({ t:'haptic', s:'light'|'medium'|... })
//
//   iOS -> JS (respuesta a loadModel):
//     window.NYXEL_onModelData('<base64 raw .glb>')
//
// El HTML vive en DavizinIOS/NyxelV2/Resources/rouk3d.html y espera los GLBs
// `rouk.glb`, `hiphop.glb` y `sakura.glb` en el bundle principal.
//
// Reglas de layout del contenedor SwiftUI (impuestas por NyxelHome):
//   SIN GeometryReader, SIN .frame(width:), SIN .clipped(), SIN ignoresSafeArea.
//   Altura fija 540, maxWidth:.infinity, esquinas 24.

struct Hero3DWebView: UIViewRepresentable {
    @ObservedObject private var bridge = NyxelV2Bridge.shared

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()

        // Allow inline playback and autoplay — el HTML puede animar sin tap.
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        // Content controller + handler débil (evita retain cycle WKWebView <-> Coordinator).
        let userContent = WKUserContentController()
        let bridge = WeakScriptMessageHandler(target: context.coordinator)
        userContent.add(bridge, name: "nyxel")
        config.userContentController = userContent

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.scrollView.showsHorizontalScrollIndicator = false
        webView.allowsLinkPreview = false
        if #available(iOS 16.4, *) {
            webView.isInspectable = false
        }

        context.coordinator.webView = webView
        webView.navigationDelegate = context.coordinator

        // Carga el HTML del bundle con la carpeta Resources como base: así los
        // CDN HTTPS y las referencias relativas resuelven bien.
        if let htmlURL = Bundle.main.url(forResource: "rouk3d", withExtension: "html") {
            let base = htmlURL.deletingLastPathComponent()
            webView.loadFileURL(htmlURL, allowingReadAccessTo: base)
        } else {
            print("[Hero3DWebView] rouk3d.html no encontrado en el bundle")
        }

        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.refreshModes(in: uiView, version: bridge.modesVersion)
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        weak var webView: WKWebView?
        private var lastModesVersion: Int = -1

        private static let allowedModels: Set<String> = ["rouk", "sakura", "hiphop"]

        func refreshModes(in webView: WKWebView, version: Int) {
            guard version != lastModesVersion else { return }
            lastModesVersion = version
            populateModes(in: webView)
            populateHolos(in: webView)
        }

        // MARK: - WKNavigationDelegate

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            populateModes(in: webView)
            populateHolos(in: webView)
        }

        func populateModes(in webView: WKWebView) {
            let game = NyxelV2Bridge.shared.selectedGame
            let modes = DavizinModeCatalog.enabledModes(for: game)
            let payload: [[String: Any]] = modes.map { ["id": $0.id, "label": $0.label, "enabled": $0.enabled] }
            guard let data = try? JSONSerialization.data(withJSONObject: payload),
                  let json = String(data: data, encoding: .utf8) else { return }
            webView.evaluateJavaScript("window.NYXEL_setModes && window.NYXEL_setModes(\(json));", completionHandler: nil)
        }

        /// Lista de hologramas 100 % online: se derivan de los files del login
        /// cuyo mime es image/* (los que el admin sube en "Hologramas"). Si no
        /// hay ninguno, la sección se oculta en el HTML. Cada card espera la
        /// imagen vía NYXEL_setHoloImage; sin imagen, el thumb queda vacío.
        func populateHolos(in webView: WKWebView) {
            let holoFiles = KeyValidator.cachedFiles.filter { Self.isHoloFile($0) }
            NyxelActivityLog.record("Holo: \(holoFiles.count) holograma(s) detectado(s) de \(KeyValidator.cachedFiles.count) files")

            let payload: [[String: Any]] = holoFiles.map { f -> [String: Any] in
                let id = f.id ?? ""
                let name = f.ipa_label?.isEmpty == false ? f.ipa_label! : (f.name ?? id)
                return ["id": id, "name": name]
            }
            guard let data = try? JSONSerialization.data(withJSONObject: payload),
                  let json = String(data: data, encoding: .utf8) else { return }
            webView.evaluateJavaScript("window.NYXEL_setHolos && window.NYXEL_setHolos(\(json));", completionHandler: nil)

            // Descarga asíncrona de cada imagen y empuja dataURL al JS.
            guard let key = KeyValidator.currentSessionToken, !key.isEmpty else {
                NyxelActivityLog.record("Holo: sin session token para descargar imagen")
                return
            }
            let hwid = KeyValidator.getDeviceHWID()
            for f in holoFiles {
                guard let fid = f.id, !fid.isEmpty else { continue }
                Self.fetchHoloImage(id: fid, key: key, hwid: hwid) { [weak self] dataUrl in
                    guard let self, let dataUrl else { return }
                    let safeId = fid.replacingOccurrences(of: "\\", with: "\\\\")
                                    .replacingOccurrences(of: "'", with: "\\'")
                    let safeData = dataUrl.replacingOccurrences(of: "\\", with: "\\\\")
                                          .replacingOccurrences(of: "'", with: "\\'")
                    let js = "window.NYXEL_setHoloImage && window.NYXEL_setHoloImage('\(safeId)','\(safeData)');"
                    DispatchQueue.main.async { self.webView?.evaluateJavaScript(js, completionHandler: nil) }
                }
            }
        }

        /// Un file cuenta como holograma si NO reemplaza ningún archivo del
        /// juego: los modos (pecho/cuello) traen `replaces` apuntando al
        /// assetindexer; los hologramas (ej. "rgb") no tienen `replaces` ni
        /// tamaño. También acepta mime image/* o id/label con "holo".
        private static func isHoloFile(_ f: KeyFileInfo) -> Bool {
            let replaces = (f.replaces ?? "").trimmingCharacters(in: .whitespaces)
            if replaces.isEmpty { return true }
            let mime = (f.mime ?? "").lowercased()
            if mime.hasPrefix("image/") { return true }
            let id = (f.id ?? "").lowercased()
            let label = (f.ipa_label ?? "").lowercased()
            let route = (f.route ?? "").lowercased()
            return id.contains("holo") || label.contains("holo") || route.hasPrefix("/holo")
        }

        private static func fetchHoloImage(id: String, key: String, hwid: String, completion: @escaping (String?) -> Void) {
            // Prueba varias convenciones típicas para la foto del holograma.
            // El worker podría exponerla en el mismo endpoint (POST /files/<id>)
            // devolviendo image/*, o en una sub-ruta /image /photo /preview, o
            // como GET. Vamos probando hasta que una devuelva un image/*.
            let host = NyxelStringShield.workerHostDZ
            let base = "https://" + host + NyxelStringShield.pathFiles + id
            let holoBase = "https://" + host + "/api/v1/hologramas/" + id
            let holoBase2 = "https://" + host + "/api/v1/holograma/" + id
            let variants: [(String, String)] = [
                ("POST", holoBase),
                ("GET",  holoBase),
                ("POST", holoBase2),
                ("GET",  holoBase2),
                ("POST", base),
                ("GET",  base),
                ("GET",  base + "/image"),
                ("GET",  base + "/photo")
            ]
            func tryVariant(_ idx: Int) {
                if idx >= variants.count {
                    NyxelActivityLog.record("Holo: imagen \(id) no encontrada en ninguna variante")
                    completion(nil); return
                }
                let (method, urlStr) = variants[idx]
                guard let url = URL(string: urlStr) else { tryVariant(idx + 1); return }
                var request = URLRequest(url: url)
                request.httpMethod = method
                request.setValue(NyxelStringShield.contentTypeJSON, forHTTPHeaderField: "Content-Type")
                request.setValue(key, forHTTPHeaderField: NyxelStringShield.headerKey)
                request.setValue(hwid, forHTTPHeaderField: NyxelStringShield.headerHWID)
                KeyValidator.applySecurityHeaders(to: &request)
                request.timeoutInterval = 12
                if method == "POST" {
                    request.httpBody = try? JSONSerialization.data(withJSONObject: ["key": key, "udid": hwid])
                }
                NyxelCertPinning.shared.session.dataTask(with: request) { data, resp, _ in
                    let http = resp as? HTTPURLResponse
                    let status = http?.statusCode ?? -1
                    let ct = http?.value(forHTTPHeaderField: "Content-Type") ?? ""
                    let bytes = data?.count ?? 0
                    let pathOnly = URL(string: urlStr)?.path ?? urlStr
                    if status != 200, let d = data, !d.isEmpty, bytes < 400 {
                        let body = String(data: d, encoding: .utf8) ?? ""
                        NyxelActivityLog.record("Holo[\(id)] \(method) \(pathOnly) → \(status) body=\(body)")
                    } else {
                        NyxelActivityLog.record("Holo[\(id)] \(method) \(pathOnly) → \(status) ct=\(ct) \(bytes)B")
                    }
                    guard status == 200, let data, !data.isEmpty else {
                        tryVariant(idx + 1); return
                    }
                    // Acepta image/* directo, o JSON con { image_url | photo | data_url | base64 }
                    if ct.lowercased().hasPrefix("image/") {
                        let dataUrl = "data:\(ct);base64,\(data.base64EncodedString())"
                        completion(dataUrl); return
                    }
                    if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                        if let b64 = (obj["base64"] ?? obj["data_url"]) as? String, !b64.isEmpty {
                            let payload = b64.contains(",") ? b64 : "data:image/png;base64,\(b64)"
                            completion(payload); return
                        }
                        if let url2 = (obj["image_url"] ?? obj["photo"] ?? obj["url"]) as? String, let u = URL(string: url2) {
                            URLSession.shared.dataTask(with: u) { d2, r2, _ in
                                let m = (r2 as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Type") ?? "image/png"
                                guard let d2, !d2.isEmpty else { tryVariant(idx + 1); return }
                                completion("data:\(m);base64,\(d2.base64EncodedString())")
                            }.resume()
                            return
                        }
                        let snippet = String(data: data.prefix(300), encoding: .utf8) ?? ""
                        NyxelActivityLog.record("Holo[\(id)] JSON sin campo imagen: \(snippet)")
                    }
                    tryVariant(idx + 1)
                }.resume()
            }
            tryVariant(0)
        }

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard message.name == "nyxel",
                  let body = message.body as? [String: Any],
                  let t = body["t"] as? String else { return }

            switch t {
            case "loadModel":
                guard let name = body["name"] as? String,
                      Coordinator.allowedModels.contains(name) else {
                    print("[Hero3DWebView] loadModel con nombre invalido")
                    return
                }
                loadModel(named: name)

            case "haptic":
                let style = (body["s"] as? String) ?? "light"
                playHaptic(style: style)

            case "selectMode":
                let modeId = (body["id"] as? String) ?? ""
                if !modeId.isEmpty, let mode = DavizinModeCatalog.mode(id: modeId) {
                    NyxelV2Bridge.shared.selectedMode = mode
                    NyxelActivityLog.record("WebView: modo seleccionado → \(mode.id)")
                }

            case "inject":
                let modeId = (body["id"] as? String) ?? ""
                handleInject(modeId: modeId)

            case "fetchAsset":
                if let rid = body["requestID"] as? Int {
                    let js = "window.NYXEL_onAsset && window.NYXEL_onAsset(\(rid), null);"
                    DispatchQueue.main.async { [weak self] in self?.webView?.evaluateJavaScript(js, completionHandler: nil) }
                }

            case "fetchPortraitProfile":
                if let rid = body["requestID"] as? Int {
                    let js = "window.NYXEL_onPortraitProfile && window.NYXEL_onPortraitProfile(\(rid), null);"
                    DispatchQueue.main.async { [weak self] in self?.webView?.evaluateJavaScript(js, completionHandler: nil) }
                }

            case "fetchOutfitTexture":
                if let rid = body["requestID"] as? Int {
                    let js = "window.NYXEL_onOutfitTexture && window.NYXEL_onOutfitTexture(\(rid), null);"
                    DispatchQueue.main.async { [weak self] in self?.webView?.evaluateJavaScript(js, completionHandler: nil) }
                }

            default:
                break
            }
        }

        private func handleInject(modeId: String) {
            let bridge = NyxelV2Bridge.shared
            if !modeId.isEmpty, let mode = DavizinModeCatalog.mode(id: modeId) {
                bridge.selectedMode = mode
            }
            guard bridge.selectedMode != nil else {
                NyxelActivityLog.record("inject: sin modo seleccionado")
                sendResult(success: false, msg: "Sin modo seleccionado")
                return
            }
            NyxelActivityLog.record("inject: iniciando modo=\(bridge.selectedMode?.id ?? "?")")
            bridge.inject { [weak self] success, msg in
                self?.sendResult(success: success, msg: msg)
            }
        }

        private func sendResult(success: Bool, msg: String) {
            let escaped = msg.replacingOccurrences(of: "'", with: "\\'")
            let js = "window.NYXEL_onInjectResult && window.NYXEL_onInjectResult(\(success ? "true" : "false"), '\(escaped)');"
            DispatchQueue.main.async { [weak self] in
                self?.webView?.evaluateJavaScript(js, completionHandler: nil)
            }
        }

        private func loadModel(named name: String) {
            guard let url = Bundle.main.url(forResource: name, withExtension: "glb"),
                  let data = try? Data(contentsOf: url) else {
                print("[Hero3DWebView] GLB '\(name).glb' no encontrado en bundle")
                return
            }
            let b64 = data.base64EncodedString()
            // base64 solo contiene [A-Za-z0-9+/=], sin comillas ni backslashes -> interpolación segura.
            let js = "window.NYXEL_onModelData && window.NYXEL_onModelData('\(b64)');"
            DispatchQueue.main.async { [weak self] in
                self?.webView?.evaluateJavaScript(js, completionHandler: nil)
            }
        }

        private func playHaptic(style: String) {
            let s: UIImpactFeedbackGenerator.FeedbackStyle
            switch style {
            case "medium": s = .medium
            case "heavy":  s = .heavy
            case "rigid":  if #available(iOS 13.0, *) { s = .rigid } else { s = .medium }
            case "soft":   if #available(iOS 13.0, *) { s = .soft }  else { s = .light }
            default:       s = .light
            }
            DispatchQueue.main.async {
                let gen = UIImpactFeedbackGenerator(style: s)
                gen.prepare()
                gen.impactOccurred()
            }
        }
    }
}

// Proxy con referencia débil para el message handler (WKUserContentController
// retiene al handler; si el handler retuviera al Coordinator / WebView, retain cycle).
private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: WKScriptMessageHandler?
    init(target: WKScriptMessageHandler) {
        self.target = target
        super.init()
    }
    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        target?.userContentController(userContentController, didReceive: message)
    }
}
