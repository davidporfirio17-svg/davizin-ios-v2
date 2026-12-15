import Foundation
import UIKit

// Genera un archivo .shortcut (plist) con las acciones dadas y lo abre
// con el share sheet. iOS reconoce la extensión y ofrece "Agregar atajo"
// → el usuario confirma una sola vez y queda en Mis Atajos.
//
// Requiere que el usuario haya activado "Permitir atajos no verificados"
// en Ajustes → Atajos si nunca lo ha hecho.

enum NyxelShortcutExporter {
    static func exportInyectar(from presenter: UIViewController) {
        let plist = makeOpenURLPlist(deepLink: "nyxelext://inject",
                                     openAppBundle: "com.dts.freefireth",
                                     tintRed: 236, tintGreen: 88, tintBlue: 51)
        present(plist: plist, name: "Inyectar NYXEL", from: presenter)
    }

    static func exportLimpiar(from presenter: UIViewController) {
        let plist = makeOpenURLPlist(deepLink: "nyxelext://clean",
                                     openAppBundle: "com.dts.freefireth",
                                     tintRed: 128, tintGreen: 128, tintBlue: 140)
        present(plist: plist, name: "Limpiar NYXEL", from: presenter)
    }

    // MARK: - Plist builder
    private static func makeOpenURLPlist(deepLink: String,
                                         openAppBundle: String,
                                         tintRed: Int, tintGreen: Int, tintBlue: Int) -> Data {
        // Color tint como entero empacado RGBA
        let color = ((tintRed & 0xFF) << 24) | ((tintGreen & 0xFF) << 16) | ((tintBlue & 0xFF) << 8) | 0xFF
        let colorInt = Int32(bitPattern: UInt32(color))

        let openURLAction: [String: Any] = [
            "WFWorkflowActionIdentifier": "is.workflow.actions.openurl",
            "WFWorkflowActionParameters": [
                "WFInput": [
                    "Value": [
                        "string": deepLink
                    ],
                    "WFSerializationType": "WFTextTokenString"
                ]
            ]
        ]

        let openAppAction: [String: Any] = [
            "WFWorkflowActionIdentifier": "is.workflow.actions.openapp",
            "WFWorkflowActionParameters": [
                "WFAppIdentifier": openAppBundle
            ]
        ]

        let root: [String: Any] = [
            "WFWorkflowClientVersion": "2500",
            "WFWorkflowMinimumClientVersion": 900,
            "WFWorkflowIcon": [
                "WFWorkflowIconStartColor": NSNumber(value: colorInt),
                "WFWorkflowIconGlyphNumber": 61440
            ],
            "WFWorkflowImportQuestions": [],
            "WFWorkflowInputContentItemClasses": [
                "WFAppContentItem",
                "WFAppStoreAppContentItem",
                "WFContactContentItem",
                "WFDateContentItem",
                "WFEmailAddressContentItem",
                "WFGenericFileContentItem",
                "WFImageContentItem",
                "WFiTunesProductContentItem",
                "WFLocationContentItem",
                "WFDCMapsLinkContentItem",
                "WFAVAssetContentItem",
                "WFPDFContentItem",
                "WFPhoneNumberContentItem",
                "WFRichTextContentItem",
                "WFSafariWebPageContentItem",
                "WFStringContentItem",
                "WFURLContentItem"
            ],
            "WFWorkflowTypes": ["NCWidget", "WatchKit"],
            "WFQuickActionSurfaces": [],
            "WFWorkflowHasShortcutInputVariables": false,
            "WFWorkflowHasOutputFallback": false,
            "WFWorkflowActions": [openURLAction, openAppAction]
        ]

        do {
            return try PropertyListSerialization.data(fromPropertyList: root,
                                                     format: .binary, options: 0)
        } catch {
            return Data()
        }
    }

    private static func present(plist: Data, name: String, from presenter: UIViewController) {
        guard !plist.isEmpty else { return }
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(name).shortcut")
        do {
            try plist.write(to: tmp, options: .atomic)
        } catch {
            NyxelLogStore.shared.append(.warn, "No pude escribir .shortcut: \(error.localizedDescription)")
            return
        }

        // Preferimos abrir el archivo directamente: iOS registra .shortcut
        // y Atajos se abre con el preview para agregar.
        let av = UIActivityViewController(activityItems: [tmp], applicationActivities: nil)
        if let pop = av.popoverPresentationController {
            pop.sourceView = presenter.view
            pop.sourceRect = CGRect(x: presenter.view.bounds.midX,
                                    y: presenter.view.bounds.midY,
                                    width: 0, height: 0)
            pop.permittedArrowDirections = []
        }
        presenter.present(av, animated: true)
    }
}
