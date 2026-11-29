import UIKit
import Intents
import IntentsUI

final class NyxelShortcutsSetupController: UIViewController {

    struct ShortcutItem {
        let title: String
        let subtitle: String
        let activityType: String
        let icon: String
    }

    private let shortcuts: [ShortcutItem] = [
        ShortcutItem(title: "Inyectar", subtitle: "Activa la configuración seleccionada", activityType: "nyxelext.shortcut.inject", icon: "bolt.fill"),
        ShortcutItem(title: "Limpiar sesión", subtitle: "Desactiva y limpia la sesión actual", activityType: "nyxelext.shortcut.clean", icon: "arrow.uturn.backward"),
        ShortcutItem(title: "Automático", subtitle: "Inyecta, abre el juego y limpia solo", activityType: "nyxelext.shortcut.auto", icon: "play.fill"),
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
        header.setNyxelLetterSpacing(0.3)

        let title = UILabel()
        title.text = "Configura tus atajos"
        title.font = .systemFont(ofSize: 22, weight: .bold)
        title.textColor = .white
        title.textAlignment = .center

        let desc = UILabel()
        desc.text = "Toca \"Agregar\" en cada atajo que quieras. Se añade a Siri y a la app Atajos con un solo toque."
        desc.font = .systemFont(ofSize: 14, weight: .regular)
        desc.textColor = UIColor.white.withAlphaComponent(0.55)
        desc.textAlignment = .center
        desc.numberOfLines = 0

        let cardsStack = UIStackView()
        cardsStack.axis = .vertical
        cardsStack.spacing = 10
        for (index, shortcut) in shortcuts.enumerated() {
            cardsStack.addArrangedSubview(makeShortcutCard(shortcut, tag: index))
        }

        let infoLabel = UILabel()
        infoLabel.text = "Después de agregar, búscalos en la app Atajos. Mantén presionado → Agregar a pantalla de inicio."
        infoLabel.font = .systemFont(ofSize: 12, weight: .regular)
        infoLabel.textColor = UIColor.white.withAlphaComponent(0.35)
        infoLabel.textAlignment = .center
        infoLabel.numberOfLines = 0

        let container = UIStackView(arrangedSubviews: [header, title, desc, cardsStack, infoLabel])
        container.axis = .vertical
        container.spacing = 16
        container.setCustomSpacing(6, after: header)
        container.setCustomSpacing(10, after: title)
        container.setCustomSpacing(24, after: desc)
        container.setCustomSpacing(20, after: cardsStack)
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

    private func makeShortcutCard(_ shortcut: ShortcutItem, tag: Int) -> UIView {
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
        let item = shortcuts[sender.tag]
        presentAddShortcut(item)
    }

    private func presentAddShortcut(_ item: ShortcutItem) {
        let activity = NSUserActivity(activityType: item.activityType)
        activity.title = item.title
        activity.suggestedInvocationPhrase = item.title
        activity.isEligibleForSearch = true
        activity.isEligibleForPrediction = true
        activity.persistentIdentifier = item.activityType

        let shortcut = INShortcut(userActivity: activity)
        let vc = INUIAddVoiceShortcutViewController(shortcut: shortcut)
        vc.delegate = self
        present(vc, animated: true)
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }
}

extension NyxelShortcutsSetupController: INUIAddVoiceShortcutViewControllerDelegate {
    func addVoiceShortcutViewController(_ controller: INUIAddVoiceShortcutViewController, didFinishWith voiceShortcut: INVoiceShortcut?, error: Error?) {
        controller.dismiss(animated: true) {
            if voiceShortcut != nil {
                DavizinToastCenter.shared.show(title: "Atajo agregado", kind: .success)
            }
        }
    }

    func addVoiceShortcutViewControllerDidCancel(_ controller: INUIAddVoiceShortcutViewController) {
        controller.dismiss(animated: true)
    }
}

private extension UILabel {
    func setNyxelLetterSpacing(_ spacing: CGFloat) {
        guard let text = self.text else { return }
        let attributed = NSMutableAttributedString(string: text)
        attributed.addAttribute(.kern, value: spacing, range: NSRange(location: 0, length: text.count))
        self.attributedText = attributed
    }
}
