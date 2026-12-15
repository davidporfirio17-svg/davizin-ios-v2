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
            let game = NyxelV2Bridge.shared.selectedGame
            let isFFMax = game == .freeFireMax
            let cached = KeyValidator.cachedFiles
            let allHoloFiles = cached.filter { Self.isHoloFile($0) }
            NyxelLogStore.shared.append(.info, "Holo · entorno=\(isFFMax ? "FF Max" : "FF Normal") · cache=\(cached.count) files · hologramas=\(allHoloFiles.count)")
            for f in allHoloFiles {
                let id = f.id ?? "?"
                let suf = id.hasSuffix("-ff") ? "-ff" : "(sin sufijo)"
                let thumb = f.thumbnail?.route ?? "SIN ROUTE"
                NyxelLogStore.shared.append(.info, "Holo · candidato id=\(id) suf=\(suf) thumb=\(thumb)")
            }
            let tierFiltered = allHoloFiles.filter { KeyValidator.canAccessHologram($0) }
            NyxelLogStore.shared.append(.info, "Holo · tier=\(KeyValidator.currentTier) · \(tierFiltered.count) tras filtro tier")
            let holoFiles = tierFiltered.filter { f in
                let id = f.id ?? ""
                let isFFNormalEntry = id.hasSuffix("-ff")
                return isFFMax ? !isFFNormalEntry : isFFNormalEntry
            }
            NyxelLogStore.shared.append(.info, "Holo · \(holoFiles.count) visible(s) tras filtro \(isFFMax ? "no-ff" : "-ff")")

            let payload: [[String: Any]] = holoFiles.map { f -> [String: Any] in
                let id = f.id ?? ""
                let name = f.ipa_label?.isEmpty == false ? f.ipa_label! : (f.name ?? id)
                return ["id": id, "name": name]
            }
            guard let data = try? JSONSerialization.data(withJSONObject: payload),
                  let json = String(data: data, encoding: .utf8) else { return }
            webView.evaluateJavaScript("window.NYXEL_setHolos && window.NYXEL_setHolos(\(json));", completionHandler: nil)

            // Descarga asíncrona de cada imagen y empuja dataURL al JS.
            // Usamos el key REAL del bridge (no `currentSessionToken` que viene
            // enmascarado como "NX-•••••XXXX" y el worker lo rechaza con 401).
            let key = NyxelV2Bridge.shared.sessionKey
            guard !key.isEmpty else {
                NyxelActivityLog.record("Holo: sin session key para descargar imagen")
                return
            }
            let hwid = KeyValidator.getDeviceHWID()
            for f in holoFiles {
                guard let fid = f.id, !fid.isEmpty,
                      let thumbRoute = f.thumbnail?.route, !thumbRoute.isEmpty else {
                    NyxelLogStore.shared.append(.warn, "Holo[\(f.id ?? "?")] SIN thumbnail.route — skip")
                    continue
                }
                let method = (f.thumbnail?.method ?? "POST").uppercased()
                NyxelLogStore.shared.append(.info, "Holo[\(fid)] descargando thumb \(method) \(thumbRoute)")
                Self.fetchHoloImage(id: fid, route: thumbRoute, method: method, key: key, hwid: hwid) { [weak self] dataUrl in
                    guard let self else { return }
                    guard let dataUrl else {
                        NyxelLogStore.shared.append(.error, "Holo[\(fid)] thumb FAIL (sin dataURL)")
                        return
                    }
                    NyxelLogStore.shared.append(.info, "Holo[\(fid)] thumb OK · empujando a WebView")
                    let safeId = fid.replacingOccurrences(of: "\\", with: "\\\\")
                                    .replacingOccurrences(of: "'", with: "\\'")
                    let safeData = dataUrl.replacingOccurrences(of: "\\", with: "\\\\")
                                          .replacingOccurrences(of: "'", with: "\\'")
                    let js = "window.NYXEL_setHoloImage && window.NYXEL_setHoloImage('\(safeId)','\(safeData)');"
                    DispatchQueue.main.async { self.webView?.evaluateJavaScript(js, completionHandler: nil) }
                }
            }
        }

        /// El worker marca cada file con `category: "holograms"` cuando es
        /// holograma, y `category: "files"` para los modos (pecho, cuello).
        private static func isHoloFile(_ f: KeyFileInfo) -> Bool {
            (f.category ?? "").lowercased() == "holograms"
        }

        private static func fetchHoloImage(id: String, route: String, method: String, key: String, hwid: String, completion: @escaping (String?) -> Void) {
            let urlStr = "https://" + NyxelStringShield.workerHostDZ + route
            guard let url = URL(string: urlStr) else { completion(nil); return }
            var request = URLRequest(url: url)
            request.httpMethod = method
            request.setValue(NyxelStringShield.contentTypeJSON, forHTTPHeaderField: "Content-Type")
            request.setValue(key, forHTTPHeaderField: NyxelStringShield.headerKey)
            request.setValue(hwid, forHTTPHeaderField: NyxelStringShield.headerHWID)
            KeyValidator.applySecurityHeaders(to: &request)
            request.timeoutInterval = 15
            if method == "POST" {
                request.httpBody = try? JSONSerialization.data(withJSONObject: ["key": key, "udid": hwid])
            }
            NyxelCertPinning.shared.session.dataTask(with: request) { data, resp, _ in
                let http = resp as? HTTPURLResponse
                let status = http?.statusCode ?? -1
                let ct = http?.value(forHTTPHeaderField: "Content-Type") ?? ""
                guard status == 200, let data, !data.isEmpty else {
                    let body: String = data.flatMap { String(data: $0.prefix(200), encoding: .utf8) } ?? ""
                    NyxelLogStore.shared.append(.error, "Holo[\(id)] HTTP \(status) \(method) \(route) body=\(body)")
                    completion(nil); return
                }
                let mime = ct.lowercased().hasPrefix("image/") ? ct : "image/png"
                let dataUrl = "data:\(mime);base64,\(data.base64EncodedString())"
                NyxelLogStore.shared.append(.info, "Holo[\(id)] HTTP 200 · \(data.count)B · mime=\(mime)")
                completion(dataUrl)
            }.resume()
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

            case "selectHolo":
                let holoId = (body["id"] as? String) ?? ""
                NyxelV2Bridge.shared.selectedHoloId = holoId
                NyxelActivityLog.record("WebView: holo seleccionado → '\(holoId)'")

            case "inject":
                let modeId = (body["id"] as? String) ?? ""
                let holoId = (body["holo"] as? String) ?? ""
                // El visor mete el holo en cada payload. Lo guardamos en el
                // bridge para que el botón de Preflight también lo encadene.
                NyxelV2Bridge.shared.selectedHoloId = holoId
                handleInject(modeId: modeId, holoId: holoId)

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

        private func handleInject(modeId: String, holoId: String = "") {
            let bridge = NyxelV2Bridge.shared

            // Log visible para que en Cuenta se pueda confirmar qué recibió
            // Swift desde el WebView: así si holoId queda vacío sabemos que la
            // ruleta del visor quedó en SIN HOLO al momento de inyectar.
            NyxelLogStore.shared.append(.info,
                "WebView → inject payload · modo='\(modeId)' · holo='\(holoId)'")

            // Si el usuario eligió un modo del mapa, lo marcamos. Si no eligió
            // modo pero sí holograma, el holo entra como modo sintético para
            // que el inyector lo trate como cualquier otro slot.
            if !modeId.isEmpty, let mode = DavizinModeCatalog.mode(id: modeId) {
                bridge.selectedMode = mode
            }

            // Primera inyección: el modo normal (si hay).
            let shouldRunMode = !modeId.isEmpty && bridge.selectedMode != nil
            let injectHolo: (@escaping (Bool, String) -> Void) -> Void = { [weak self] done in
                guard !holoId.isEmpty else { done(true, ""); return }
                let holoMode = DavizinMode(id: holoId,
                                           label: "Holograma \(holoId)",
                                           enabled: true)
                let prev = bridge.selectedMode
                bridge.selectedMode = holoMode
                NyxelActivityLog.record("inject: iniciando holo=\(holoId)")
                NyxelLogStore.shared.append(.info, "Holo · inyectando \(holoId)")
                bridge.inject { success, msg in
                    bridge.selectedMode = prev
                    done(success, msg)
                    _ = self
                }
            }

            if shouldRunMode {
                NyxelActivityLog.record("inject: iniciando modo=\(bridge.selectedMode?.id ?? "?")\(holoId.isEmpty ? "" : " + holo=\(holoId)")")
                bridge.inject { [weak self] success, msg in
                    guard success else {
                        self?.sendResult(success: false, msg: msg)
                        return
                    }
                    // Modo OK → encadenamos holograma si lo hay.
                    injectHolo { holoOk, holoMsg in
                        if holoId.isEmpty {
                            self?.sendResult(success: true, msg: msg)
                        } else if holoOk {
                            self?.sendResult(success: true, msg: "\(msg) · holograma vinculado")
                        } else {
                            self?.sendResult(success: false, msg: "Modo OK, pero holograma falló: \(holoMsg)")
                        }
                    }
                }
            } else if !holoId.isEmpty {
                // Sin modo, solo holograma.
                NyxelActivityLog.record("inject: iniciando SOLO holo=\(holoId)")
                injectHolo { [weak self] ok, msg in
                    self?.sendResult(success: ok, msg: ok ? "Holograma vinculado" : msg)
                }
            } else {
                NyxelActivityLog.record("inject: sin modo ni holo seleccionado")
                sendResult(success: false, msg: "Sin modo ni holograma seleccionado")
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
