import UIKit

final class NyxelShortcutsSetupController: UIViewController {

    struct ShortcutItem {
        let title: String
        let subtitle: String
        let urlScheme: String
        let icon: String
    }

    private let shortcuts: [ShortcutItem] = [
        ShortcutItem(title: "Inyectar", subtitle: "Activa la configuración seleccionada", urlScheme: "nyxelext://inject", icon: "bolt.fill"),
        ShortcutItem(title: "Limpiar sesión", subtitle: "Desactiva y limpia la sesión actual", urlScheme: "nyxelext://clean", icon: "arrow.uturn.backward"),
        ShortcutItem(title: "Automático", subtitle: "Inyecta, abre el juego y limpia solo", urlScheme: "nyxelext://auto", icon: "play.fill"),
    ]

    private let accentColor = UIColor(red: 0.18, green: 0.71, blue: 1.0, alpha: 1.0)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.03, green: 0.04, blue: 0.08, alpha: 1.0)

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)

        let closeButton = UIButton(type: .system)
        closeButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        closeButton.tintColor = UIColor.white.withAlphaComponent(0.4)
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(closeButton)

        let header = UILabel()
        header.text = "ATAJOS RÁPIDOS"
        header.font = .systemFont(ofSize: 11, weight: .heavy)
        header.textColor = accentColor
        header.textAlignment = .center
        setLetterSpacing(header, 0.3)

        let title = UILabel()
        title.text = "Configura tus atajos"
        title.font = .systemFont(ofSize: 22, weight: .bold)
        title.textColor = .white
        title.textAlignment = .center

        let quickTip = makeTipCard(
            icon: "hand.tap.fill",
            text: "Mantén presionado el ícono de Nyxel External en tu pantalla de inicio para ver acciones rápidas."
        )

        let divider = UIView()
        divider.backgroundColor = UIColor.white.withAlphaComponent(0.08)
        divider.translatesAutoresizingMaskIntoConstraints = false
        divider.heightAnchor.constraint(equalToConstant: 1).isActive = true

        let manualHeader = UILabel()
        manualHeader.text = "AGREGAR A PANTALLA DE INICIO"
        manualHeader.font = .systemFont(ofSize: 11, weight: .heavy)
        manualHeader.textColor = accentColor
        manualHeader.textAlignment = .center
        setLetterSpacing(manualHeader, 0.3)

        let manualDesc = UILabel()
        manualDesc.text = "Copia el enlace, crea un atajo en la app Atajos con la acción \"Abrir URL\" y pega el enlace. Luego agrégalo a tu pantalla de inicio."
        manualDesc.font = .systemFont(ofSize: 13, weight: .regular)
        manualDesc.textColor = UIColor.white.withAlphaComponent(0.5)
        manualDesc.textAlignment = .center
        manualDesc.numberOfLines = 0

        let cardsStack = UIStackView()
        cardsStack.axis = .vertical
        cardsStack.spacing = 10
        for (index, shortcut) in shortcuts.enumerated() {
            cardsStack.addArrangedSubview(makeShortcutCard(shortcut, tag: index))
        }

        let openShortcutsBtn = UIButton(type: .system)
        openShortcutsBtn.setTitle("  ABRIR APP ATAJOS", for: .normal)
        openShortcutsBtn.setImage(UIImage(systemName: "square.on.square"), for: .normal)
        openShortcutsBtn.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        openShortcutsBtn.tintColor = .white
        openShortcutsBtn.backgroundColor = UIColor.white.withAlphaComponent(0.1)
        openShortcutsBtn.layer.cornerRadius = 12
        openShortcutsBtn.layer.cornerCurve = .continuous
        openShortcutsBtn.contentEdgeInsets = UIEdgeInsets(top: 14, left: 20, bottom: 14, right: 20)
        openShortcutsBtn.addTarget(self, action: #selector(openShortcutsApp), for: .touchUpInside)

        let container = UIStackView(arrangedSubviews: [
            header, title, quickTip, divider, manualHeader, manualDesc, cardsStack, openShortcutsBtn
        ])
        container.axis = .vertical
        container.spacing = 16
        container.setCustomSpacing(6, after: header)
        container.setCustomSpacing(20, after: title)
        container.setCustomSpacing(20, after: quickTip)
        container.setCustomSpacing(16, after: divider)
        container.setCustomSpacing(8, after: manualHeader)
        container.setCustomSpacing(16, after: manualDesc)
        container.setCustomSpacing(20, after: cardsStack)
        container.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(container)

        NSLayoutConstraint.activate([
            closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            closeButton.widthAnchor.constraint(equalToConstant: 32),
            closeButton.heightAnchor.constraint(equalToConstant: 32),
            scroll.topAnchor.constraint(equalTo: closeButton.bottomAnchor, constant: 8),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            container.topAnchor.constraint(equalTo: scroll.topAnchor, constant: 8),
            container.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            container.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            container.bottomAnchor.constraint(equalTo: scroll.bottomAnchor, constant: -32),
        ])
    }

    private func makeTipCard(icon: String, text: String) -> UIView {
        let card = UIView()
        card.backgroundColor = accentColor.withAlphaComponent(0.08)
        card.layer.cornerRadius = 12
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 0.5
        card.layer.borderColor = accentColor.withAlphaComponent(0.2).cgColor

        let iconView = UIImageView(image: UIImage(systemName: icon))
        iconView.tintColor = accentColor
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let label = UILabel()
        label.text = text
        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.textColor = UIColor.white.withAlphaComponent(0.7)
        label.numberOfLines = 0

        let row = UIStackView(arrangedSubviews: [iconView, label])
        row.axis = .horizontal
        row.alignment = .top
        row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(row)

        NSLayoutConstraint.activate([
            iconView.widthAnchor.constraint(equalToConstant: 22),
            iconView.heightAnchor.constraint(equalToConstant: 22),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
        ])
        return card
    }

    private func makeShortcutCard(_ shortcut: ShortcutItem, tag: Int) -> UIView {
        let card = UIView()
        card.backgroundColor = UIColor.white.withAlphaComponent(0.06)
        card.layer.cornerRadius = 14
        card.layer.cornerCurve = .continuous
        card.layer.borderWidth = 0.5
        card.layer.borderColor = UIColor.white.withAlphaComponent(0.1).cgColor

        let iconBg = UIView()
        iconBg.backgroundColor = accentColor.withAlphaComponent(0.15)
        iconBg.layer.cornerRadius = 10
        iconBg.translatesAutoresizingMaskIntoConstraints = false

        let iconView = UIImageView(image: UIImage(systemName: shortcut.icon))
        iconView.tintColor = accentColor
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

        let copyButton = UIButton(type: .system)
        copyButton.setTitle("Copiar", for: .normal)
        copyButton.setImage(UIImage(systemName: "doc.on.doc"), for: .normal)
        copyButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        copyButton.tintColor = .white
        copyButton.backgroundColor = accentColor
        copyButton.layer.cornerRadius = 8
        copyButton.contentEdgeInsets = UIEdgeInsets(top: 7, left: 10, bottom: 7, right: 12)
        copyButton.imageEdgeInsets = UIEdgeInsets(top: 0, left: -3, bottom: 0, right: 3)
        copyButton.tag = tag
        copyButton.addTarget(self, action: #selector(copyURLTapped(_:)), for: .touchUpInside)

        let row = UIStackView(arrangedSubviews: [iconBg, textStack, copyButton])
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

    @objc private func copyURLTapped(_ sender: UIButton) {
        guard sender.tag < shortcuts.count else { return }
        let item = shortcuts[sender.tag]
        UIPasteboard.general.string = item.urlScheme
        DavizinToastCenter.shared.show(title: "Enlace copiado", subtitle: item.urlScheme, kind: .success)
    }

    @objc private func openShortcutsApp() {
        if let url = URL(string: "shortcuts://create-shortcut") {
            UIApplication.shared.open(url)
        }
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }

    private func setLetterSpacing(_ label: UILabel, _ spacing: CGFloat) {
        guard let text = label.text else { return }
        let attributed = NSMutableAttributedString(string: text)
        attributed.addAttribute(.kern, value: spacing, range: NSRange(location: 0, length: text.count))
        label.attributedText = attributed
    }
}
