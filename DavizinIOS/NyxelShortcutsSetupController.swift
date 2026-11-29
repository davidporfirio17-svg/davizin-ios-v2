import UIKit

final class NyxelShortcutsSetupController: UIViewController {

    private let shortcuts: [(title: String, subtitle: String, icon: String)] = [
        ("Inyectar", "Activa la configuración seleccionada", "bolt.fill"),
        ("Limpiar sesión", "Desactiva y limpia la sesión actual", "arrow.uturn.backward"),
        ("Automático", "Inyecta, abre el juego y limpia solo", "play.fill"),
    ]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(red: 0.03, green: 0.04, blue: 0.08, alpha: 1.0)

        let closeButton = UIButton(type: .system)
        closeButton.setImage(UIImage(systemName: "xmark.circle.fill"), for: .normal)
        closeButton.tintColor = UIColor.white.withAlphaComponent(0.4)
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false

        let header = UILabel()
        header.text = "ATAJOS RÁPIDOS"
        header.font = .systemFont(ofSize: 11, weight: .heavy)
        header.textColor = UIColor(red: 0.18, green: 0.71, blue: 1.0, alpha: 1.0)
        header.textAlignment = .center
        header.setLetterSpacing(0.3)

        let title = UILabel()
        title.text = "Tus atajos están listos"
        title.font = .systemFont(ofSize: 22, weight: .bold)
        title.textColor = .white
        title.textAlignment = .center

        let desc = UILabel()
        desc.text = "Estos atajos ya están disponibles en la app Atajos de iOS. Ábrela, busca \"Nyxel\" y agrégalos a tu pantalla de inicio."
        desc.font = .systemFont(ofSize: 14, weight: .regular)
        desc.textColor = UIColor.white.withAlphaComponent(0.55)
        desc.textAlignment = .center
        desc.numberOfLines = 0

        let cardsStack = UIStackView()
        cardsStack.axis = .vertical
        cardsStack.spacing = 10
        for shortcut in shortcuts {
            cardsStack.addArrangedSubview(makeShortcutCard(shortcut))
        }

        let openButton = UIButton(type: .system)
        openButton.setImage(UIImage(systemName: "square.grid.2x2.fill"), for: .normal)
        openButton.setTitle("  ABRIR APP ATAJOS", for: .normal)
        openButton.titleLabel?.font = .systemFont(ofSize: 14, weight: .bold)
        openButton.setTitleColor(.white, for: .normal)
        openButton.tintColor = .white
        openButton.backgroundColor = UIColor(red: 0.18, green: 0.71, blue: 1.0, alpha: 1.0)
        openButton.layer.cornerRadius = 14
        openButton.layer.cornerCurve = .continuous
        openButton.addTarget(self, action: #selector(openShortcutsApp), for: .touchUpInside)

        let stepsLabel = UILabel()
        stepsLabel.text = "1. Toca \"Abrir app Atajos\"\n2. Busca \"Nyxel External\"\n3. Mantén presionado el atajo → Agregar a inicio"
        stepsLabel.font = .systemFont(ofSize: 12, weight: .regular)
        stepsLabel.textColor = UIColor.white.withAlphaComponent(0.35)
        stepsLabel.textAlignment = .center
        stepsLabel.numberOfLines = 0

        let container = UIStackView(arrangedSubviews: [header, title, desc, cardsStack, openButton, stepsLabel])
        container.axis = .vertical
        container.spacing = 16
        container.setCustomSpacing(6, after: header)
        container.setCustomSpacing(10, after: title)
        container.setCustomSpacing(24, after: desc)
        container.setCustomSpacing(20, after: cardsStack)
        container.setCustomSpacing(14, after: openButton)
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

            openButton.heightAnchor.constraint(equalToConstant: 50),
        ])
    }

    private func makeShortcutCard(_ shortcut: (title: String, subtitle: String, icon: String)) -> UIView {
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

        let check = UIImageView(image: UIImage(systemName: "checkmark.circle.fill"))
        check.tintColor = UIColor(red: 0.30, green: 0.78, blue: 0.47, alpha: 1.0)
        check.translatesAutoresizingMaskIntoConstraints = false

        let row = UIStackView(arrangedSubviews: [iconBg, textStack, check])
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
            check.widthAnchor.constraint(equalToConstant: 22),
            check.heightAnchor.constraint(equalToConstant: 22),
            row.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            row.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            row.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
        ])

        return card
    }

    @objc private func openShortcutsApp() {
        if let url = URL(string: "shortcuts://") {
            UIApplication.shared.open(url)
        }
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }
}

private extension UILabel {
    func setLetterSpacing(_ spacing: CGFloat) {
        guard let text = self.text else { return }
        let attributed = NSMutableAttributedString(string: text)
        attributed.addAttribute(.kern, value: spacing, range: NSRange(location: 0, length: text.count))
        self.attributedText = attributed
    }
}
