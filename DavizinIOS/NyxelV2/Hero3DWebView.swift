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

    func updateUIView(_ uiView: WKWebView, context: Context) { }

    // MARK: - Coordinator

    final class Coordinator: NSObject, WKScriptMessageHandler {
        weak var webView: WKWebView?

        private static let allowedModels: Set<String> = ["rouk", "sakura", "hiphop"]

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

            default:
                break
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
