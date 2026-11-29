import UIKit

final class NyxelShortcutsSetupController: UIViewController {

    private let shortcuts: [(title: String, subtitle: String, url: String, icon: String)] = [
        ("Inyectar", "Activa la configuración seleccionada", "nyxelext://inject", "bolt.fill"),
        ("Limpiar sesión", "Desactiva y limpia la sesión actual", "nyxelext://clean", "arrow.uturn.backward"),
        ("Automático", "Inyecta, abre el juego y limpia solo", "nyxelext://auto", "play.fill"),
    ]

    private let stack = UIStackView()
    private var activeFileURL: URL?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.03, green: 0.04, blue: 0.08, alpha: 1.0)

        let header = UILabel()
        header.text = "ATAJOS RÁPIDOS"
        header.font = .systemFont(ofSize: 11, weight: .heavy)
        header.textColor = UIColor(red: 0.18, green: 0.71, blue: 1.0, alpha: 1.0)
        header.letterSpacing(0.3)
        header.textAlignment = .center

        let title = UILabel()
        title.text = "Configura tus atajos"
        title.font = .systemFont(ofSize: 22, weight: .bold)
        title.textColor = .white
        title.textAlignment = .center

        let desc = UILabel()
        desc.text = "Agrega atajos a tu pantalla de inicio para activar o desactivar con un solo toque."
        desc.font = .systemFont(ofSize: 14, weight: .regular)
        desc.textColor = UIColor.white.withAlphaComponent(0.55)
        desc.textAlignment = .center
        desc.numberOfLines = 0

        let closeButton = UIButton(type: .system)
        closeButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        closeButton.tintColor = UIColor.white.withAlphaComponent(0.4)
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false

        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false

        for (index, shortcut) in shortcuts.enumerated() {
            let card = makeShortcutCard(shortcut, tag: index)
            stack.addArrangedSubview(card)
        }

        let infoLabel = UILabel()
        infoLabel.text = "Cada atajo se abre en la app Atajos de iOS. Desde ahí puedes agregarlo a tu pantalla de inicio."
        infoLabel.font = .systemFont(ofSize: 12, weight: .regular)
        infoLabel.textColor = UIColor.white.withAlphaComponent(0.35)
        infoLabel.textAlignment = .center
        infoLabel.numberOfLines = 0

        let container = UIStackView(arrangedSubviews: [header, title, desc, stack, infoLabel])
        container.axis = .vertical
        container.spacing = 16
        container.setCustomSpacing(6, after: header)
        container.setCustomSpacing(10, after: title)
        container.setCustomSpacing(24, after: desc)
        container.setCustomSpacing(20, after: stack)
        container.translatesAutoresizingMaskIntoConstraints = false

        view.addSubview(container)
        view.addSubview(closeButton)

        NSLayoutConstraint.activate([
            closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            closeButton.widthAnchor.constraint(equalToConstant: 32),
            closeButton.heightAnchor.constraint(equalToConstant: 32),

            container.topAnchor.constraint(equalTo: closeButton.bottomAnchor, constant: 16),
            container.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            container.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
        ])
    }

    private func makeShortcutCard(_ shortcut: (title: String, subtitle: String, url: String, icon: String), tag: Int) -> UIView {
        let card = UIView()
        card.backgroundColor = UIColor.white.withAlphaComponent(0.06)
        card.layer.cornerRadius = 14
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 0.5
        card.layer.borderColor = UIColor.white.withAlphaComponent(0.1).cgColor

        let iconBg = UIView()
        iconBg.backgroundColor = UIColor(red: 0.18, green: 0.71, blue: 1.0, alpha: 0.15)
        iconBg.layer.cornerRadius = 10
        iconBg.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(image: UIImage(systemName: shortcut.icon))
        iconView.tintColor = UIColor(red: 0.18, green: 0.71, blue: 1.0, alpha: 1.0)
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconBg.addSubview(iconView)

        let titleLabel = UILabel()
        titleLabel.text = shortcut.title
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = .white

        let subtitleLabel = UILabel()
        subtitleLabel.text = shortcut.subtitle
        subtitleLabel.font = .systemFont(ofSize: 12, weight: .regular)
        subtitleLabel.textColor = UIColor.white.withAlphaComponent(0.5)

        let textStack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
        textStack.axis = .vertical
        textStack.spacing = 2

        let addButton = UIButton(type: .system)
        addButton.setTitle("Agregar", for: .normal)
        addButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .bold)
        addButton.setTitleColor(.white, for: .normal)
        addButton.backgroundColor = UIColor(red: 0.18, green: 0.71, blue: 1.0, alpha: 1.0)
        addButton.layer.cornerRadius = 8
        addButton.contentEdgeInsets = UIEdgeInsets(top: 7, left: 14, bottom: 7, right: 14)
        addButton.tag = tag
        addButton.addTarget(self, action: #selector(addShortcutTapped(_:)), for: .touchUpInside)

        let row = UIStackView(arrangedSubviews: [iconBg, textStack, addButton])
        row.axis = .horizontal
        row.alignment = .center
        row.spacing = 12
        row.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(row)

        NSLayoutConstraint.activate([
            iconBg.widthAnchor.constraint(equalToConstant: 40),
            iconBg.heightAnchor.constraint(equalToConstant: 40),
            iconView.centerXAnchor.constraint(equalTo: iconBg.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconBg.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 18),
            iconView.heightAnchor.constraint(equalToConstant: 18),

            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
        ])

        return card
    }

    @objc private func addShortcutTapped(_ sender: UIButton) {
        guard sender.tag < shortcuts.count else { return }
        let shortcut = shortcuts[sender.tag]
        installShortcut(name: shortcut.title, url: shortcut.url, from: sender)
    }

    private func installShortcut(name: String, url: String, from sourceView: UIView) {
        let actions: [[String: Any]] = [
            [
                "WFWorkflowActionIdentifier": "is.workflow.actions.openurl",
                "WFWorkflowActionParameters": [
                    "WFInput": [
                        "Value": [
                            "attachmentsByRange": [String: Any](),
                            "string": url
                        ],
                        "WFSerializationType": "WFTextTokenString"
                    ]
                ]
            ]
        ]
        let plist: [String: Any] = [
            "WFWorkflowActions": actions,
            "WFWorkflowClientVersion": "2302.0.4",
            "WFWorkflowHasShortcutInputVariables": false,
            "WFWorkflowIcon": [
                "WFWorkflowIconGlyphNumber": 59511,
                "WFWorkflowIconStartColor": 4282601983
            ],
            "WFWorkflowImportQuestions": [],
            "WFWorkflowMinimumClientVersion": 900,
            "WFWorkflowMinimumClientVersionString": "900",
            "WFWorkflowName": name,
            "WFWorkflowTypes": ["WatchKit", "NCWidget"]
        ]
        guard let data = try? PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0) else {
            DavizinToastCenter.shared.show(title: "Error al crear el atajo", kind: .danger)
            return
        }
        let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(name).shortcut")
        do {
            try data.write(to: fileURL)
        } catch {
            DavizinToastCenter.shared.show(title: "Error al guardar el atajo", kind: .danger)
            return
        }
        activeFileURL = fileURL

        let activity = UIActivityViewController(activityItems: [fileURL], applicationActivities: nil)
        activity.popoverPresentationController?.sourceView = sourceView
        activity.popoverPresentationController?.sourceRect = sourceView.bounds
        activity.completionWithItemsHandler = { [weak self] _, completed, _, _ in
            if completed {
                DavizinToastCenter.shared.show(title: "Atajo listo", subtitle: name, kind: .success)
            }
            self?.activeFileURL = nil
        }
        present(activity, animated: true)
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }
}

private extension UILabel {
    func letterSpacing(_ spacing: CGFloat) {
        guard let text = self.text else { return }
        let attributed = NSMutableAttributedString(string: text)
        attributed.addAttribute(.kern, value: spacing, range: NSRange(location: 0, length: text.count))
        self.attributedText = attributed
    }
}
