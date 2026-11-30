import UIKit

protocol ModeSelectionViewDelegate: AnyObject {
    func modeSelectionView(_ view: ModeSelectionView, didSelect mode: DavizinMode)
    /// El VC decide cómo presentar el sheet nativo (necesita un UIViewController real).
    func modeSelectionViewDidRequestSheet(_ view: ModeSelectionView)
}

// MARK: - Categorías

private enum ModeCategory: String, CaseIterable {
    case all = "Todos"
    case pecho = "Pecho"
    case drag = "Drag"
    case antena = "Antena"
    case holograma = "Holograma"
    case otros = "Otros"

    func matches(_ mode: DavizinMode) -> Bool {
        if self == .all { return true }
        let id = mode.id.lowercased()
        let label = mode.label.lowercased()
        switch self {
        case .all: return true
        case .pecho:     return id.contains("pecho") || label.contains("pecho")
        case .drag:      return id.contains("drag") || label.contains("drag")
        case .antena:    return id.contains("antena") || label.contains("antena")
        case .holograma: return id.contains("holo") || id.contains("ff-normal") || label.contains("holo") || label.contains("ff normal")
        case .otros:
            // Excluye los que ya cayeron en categorías anteriores.
            for c: ModeCategory in [.pecho, .drag, .antena, .holograma] { if c.matches(mode) { return false } }
            return true
        }
    }
}

final class ModeSelectionView: UIView {
    weak var delegate: ModeSelectionViewDelegate?

    private let cardView = DavizinCardView()
    private let titleLabel = UILabel()
    private let footerLabel = UILabel()
    private let filterStack = UIStackView()
    private let gridStack = UIStackView() // Vertical stack de filas (cada fila con 2 chips)
    private let outerStack = UIStackView()
    private let selectionHaptic = UISelectionFeedbackGenerator()

    /// Un chip por cada caso de DavizinMode, en el mismo orden del enum.
    private var modeChips: [(mode: DavizinMode, chip: ModeChipButton)] = []
    private var filterButtons: [(category: ModeCategory, button: UIButton)] = []
    private var currentCategory: ModeCategory = .all

    private(set) var selectedMode: DavizinMode?

    override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    func setSelectedMode(_ mode: DavizinMode?) {
        selectedMode = mode
        for entry in modeChips {
            entry.chip.selectedVisual = (entry.mode.id == mode?.id)
        }
    }

    private func configure() {
        backgroundColor = .clear
        translatesAutoresizingMaskIntoConstraints = false

        titleLabel.text = "Elige tu modo"
        titleLabel.textColor = AppTheme.primaryText
        titleLabel.font = AppTheme.titleFont()
        titleLabel.textAlignment = .center
        titleLabel.adjustsFontForContentSizeCategory = true

        footerLabel.textColor = AppTheme.tertiaryText
        footerLabel.font = AppTheme.captionFont()
        footerLabel.textAlignment = .center
        footerLabel.numberOfLines = 0
        footerLabel.adjustsFontForContentSizeCategory = true
        footerLabel.text = "Mantén presionado un modo para ver el detalle."

        configureFilterBar()
        configureGrid()

        outerStack.axis = .vertical
        outerStack.alignment = .fill
        outerStack.spacing = 14
        outerStack.translatesAutoresizingMaskIntoConstraints = false
        outerStack.addArrangedSubview(titleLabel)
        outerStack.addArrangedSubview(filterStack)
        outerStack.addArrangedSubview(gridStack)
        outerStack.addArrangedSubview(footerLabel)
        outerStack.setCustomSpacing(10, after: titleLabel)
        outerStack.setCustomSpacing(16, after: filterStack)
        outerStack.setCustomSpacing(12, after: gridStack)

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.useTransparentAppearance()
        cardView.addContent(outerStack)
        addSubview(cardView)

        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 22),
            cardView.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -22),
            cardView.centerXAnchor.constraint(equalTo: centerXAnchor),
            cardView.centerYAnchor.constraint(equalTo: centerYAnchor),
            cardView.widthAnchor.constraint(lessThanOrEqualToConstant: UIDevice.current.userInterfaceIdiom == .pad ? 580 : AppTheme.contentMaximumWidth),
            outerStack.widthAnchor.constraint(greaterThanOrEqualToConstant: UIDevice.current.userInterfaceIdiom == .pad ? 360 : 260)
        ])

        rebuildGrid()
    }

    // MARK: - Filtro

    private func configureFilterBar() {
        filterStack.axis = .horizontal
        filterStack.alignment = .center
        filterStack.spacing = 8
        filterStack.distribution = .fillProportionally
        filterStack.translatesAutoresizingMaskIntoConstraints = false

        // Solo mostramos categorías que tengan al menos un modo activo
        let activeModes = DavizinModeCatalog.enabledModes()
        let availableCategories = ModeCategory.allCases.filter { cat in
            cat == .all || activeModes.contains(where: cat.matches)
        }

        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        let inner = UIStackView()
        inner.axis = .horizontal
        inner.spacing = 8
        inner.alignment = .center
        inner.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(inner)

        for cat in availableCategories {
            let btn = makeFilterButton(title: cat.rawValue)
            btn.addAction(UIAction { [weak self] _ in
                self?.setCategory(cat)
            }, for: .touchUpInside)
            filterButtons.append((cat, btn))
            inner.addArrangedSubview(btn)
        }

        filterStack.addArrangedSubview(scroll)

        NSLayoutConstraint.activate([
            scroll.heightAnchor.constraint(equalToConstant: 34),
            inner.topAnchor.constraint(equalTo: scroll.topAnchor),
            inner.bottomAnchor.constraint(equalTo: scroll.bottomAnchor),
            inner.leadingAnchor.constraint(equalTo: scroll.leadingAnchor),
            inner.trailingAnchor.constraint(equalTo: scroll.trailingAnchor),
            inner.heightAnchor.constraint(equalTo: scroll.heightAnchor)
        ])
        refreshFilterButtons()
    }

    private func makeFilterButton(title: String) -> UIButton {
        var config = UIButton.Configuration.plain()
        config.title = title
        config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 14, bottom: 6, trailing: 14)
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var out = attrs
            out.font = .systemFont(ofSize: 12, weight: .semibold)
            return out
        }
        let btn = UIButton(configuration: config)
        btn.layer.cornerRadius = 16
        btn.layer.cornerCurve = .continuous
        btn.layer.borderWidth = 1
        btn.clipsToBounds = true
        return btn
    }

    private func setCategory(_ cat: ModeCategory) {
        guard currentCategory != cat else { return }
        currentCategory = cat
        selectionHaptic.selectionChanged()
        refreshFilterButtons()
        rebuildGrid()
    }

    private func refreshFilterButtons() {
        for (cat, btn) in filterButtons {
            let active = (cat == currentCategory)
            btn.backgroundColor = active ? AppTheme.accent.withAlphaComponent(0.18) : .clear
            btn.layer.borderColor = active ? AppTheme.accent.withAlphaComponent(0.55).cgColor : AppTheme.hairline.cgColor
            btn.configuration?.baseForegroundColor = active ? AppTheme.readableAccent : AppTheme.secondaryText
        }
    }

    // MARK: - Grid

    private func configureGrid() {
        gridStack.axis = .vertical
        gridStack.alignment = .fill
        gridStack.spacing = 10
        gridStack.translatesAutoresizingMaskIntoConstraints = false
    }

    private func rebuildGrid() {
        gridStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
        modeChips.removeAll()

        let modes = DavizinModeCatalog.enabledModes().filter { currentCategory.matches($0) }

        if modes.isEmpty {
            let empty = UILabel()
            empty.text = currentCategory == .all
                ? "No hay modos activos. Activa al menos uno desde el panel."
                : "No hay modos en esta categoría."
            empty.textColor = AppTheme.tertiaryText
            empty.font = AppTheme.captionFont()
            empty.textAlignment = .center
            empty.numberOfLines = 0
            gridStack.addArrangedSubview(empty)
            return
        }

        // 2 columnas en teléfono, 3 en iPad.
        let columns = UIDevice.current.userInterfaceIdiom == .pad ? 3 : 2
        var row: UIStackView? = nil
        for (index, mode) in modes.enumerated() {
            if index % columns == 0 {
                let r = UIStackView()
                r.axis = .horizontal
                r.spacing = 10
                r.distribution = .fillEqually
                r.alignment = .fill
                row = r
                gridStack.addArrangedSubview(r)
            }
            let chip = ModeChipButton(mode: mode, symbol: iconName(for: mode))
            chip.accessibilityIdentifier = "mode." + mode.id
            chip.accessibilityHint = mode.noticeBody.isEmpty ? "Selecciona este modo para continuar." : mode.noticeBody
            chip.onTap = { [weak self] in
                guard let self else { return }
                self.selectionHaptic.selectionChanged()
                self.setSelectedMode(mode)
                self.delegate?.modeSelectionView(self, didSelect: mode)
            }
            chip.onLongPress = { [weak self] in
                guard let self else { return }
                self.delegate?.modeSelectionViewDidRequestSheet(self)
            }
            chip.selectedVisual = (selectedMode?.id == mode.id)
            row?.addArrangedSubview(chip)
            modeChips.append((mode, chip))
        }
        // Rellenar última fila con un placeholder invisible si quedó impar.
        if let last = gridStack.arrangedSubviews.last as? UIStackView,
           last.arrangedSubviews.count < columns {
            for _ in last.arrangedSubviews.count..<columns {
                let pad = UIView()
                pad.isUserInteractionEnabled = false
                last.addArrangedSubview(pad)
            }
        }
    }

    private func iconName(for mode: DavizinMode) -> String {
        let id = mode.id.lowercased()
        if id.contains("holo") || id.contains("ff-normal") { return "sparkles" }
        if id.contains("antena") { return "antenna.radiowaves.left.and.right" }
        if id.contains("drag") { return "hand.draw.fill" }
        if id.contains("pecho") { return "figure.arms.open" }
        if mode.accessTier == "pro" { return "lock.shield.fill" }
        return "slider.horizontal.3"
    }
}

// MARK: - Chip Button

private final class ModeChipButton: UIControl {
    var onTap: (() -> Void)?
    var onLongPress: (() -> Void)?

    var selectedVisual: Bool = false {
        didSet { applyState(animated: true) }
    }

    private let iconView = UIImageView()
    private let titleLbl = UILabel()
    private let checkView = UIImageView(image: UIImage(systemName: "checkmark.circle.fill"))
    private let badge = UILabel()
    private let mode: DavizinMode

    init(mode: DavizinMode, symbol: String) {
        self.mode = mode
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = 14
        layer.cornerCurve = .continuous
        layer.borderWidth = 1
        clipsToBounds = true
        backgroundColor = UIColor.white.withAlphaComponent(0.04)
        layer.borderColor = AppTheme.hairline.cgColor

        iconView.image = UIImage(systemName: symbol)
        iconView.tintColor = AppTheme.accent
        iconView.contentMode = .scaleAspectFit
        iconView.translatesAutoresizingMaskIntoConstraints = false

        titleLbl.text = mode.displayName
        titleLbl.font = .systemFont(ofSize: 13, weight: .semibold)
        titleLbl.textColor = AppTheme.primaryText
        titleLbl.numberOfLines = 2
        titleLbl.adjustsFontSizeToFitWidth = true
        titleLbl.minimumScaleFactor = 0.8
        titleLbl.translatesAutoresizingMaskIntoConstraints = false

        checkView.tintColor = AppTheme.accent
        checkView.contentMode = .scaleAspectFit
        checkView.alpha = 0
        checkView.translatesAutoresizingMaskIntoConstraints = false

        badge.text = "1×"
        badge.font = .systemFont(ofSize: 9, weight: .heavy)
        badge.textColor = AppTheme.failure
        badge.textAlignment = .center
        badge.backgroundColor = AppTheme.failure.withAlphaComponent(0.15)
        badge.layer.cornerRadius = 4
        badge.layer.masksToBounds = true
        badge.translatesAutoresizingMaskIntoConstraints = false
        badge.isHidden = !mode.oneTime
        badge.accessibilityLabel = "Uso único"

        addSubview(iconView)
        addSubview(titleLbl)
        addSubview(checkView)
        addSubview(badge)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 54),
            iconView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            iconView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 18),
            iconView.heightAnchor.constraint(equalToConstant: 18),
            titleLbl.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 10),
            titleLbl.trailingAnchor.constraint(equalTo: checkView.leadingAnchor, constant: -6),
            titleLbl.centerYAnchor.constraint(equalTo: centerYAnchor),
            checkView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            checkView.centerYAnchor.constraint(equalTo: centerYAnchor),
            checkView.widthAnchor.constraint(equalToConstant: 18),
            checkView.heightAnchor.constraint(equalToConstant: 18),
            badge.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            badge.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            badge.heightAnchor.constraint(equalToConstant: 14),
            badge.widthAnchor.constraint(greaterThanOrEqualToConstant: 22)
        ])

        addTarget(self, action: #selector(pressDown), for: [.touchDown])
        addTarget(self, action: #selector(pressUp), for: [.touchUpInside])
        addTarget(self, action: #selector(pressCancel), for: [.touchUpOutside, .touchCancel])

        let longPress = UILongPressGestureRecognizer(target: self, action: #selector(longPressed(_:)))
        longPress.minimumPressDuration = 0.45
        addGestureRecognizer(longPress)

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = mode.displayName + (mode.oneTime ? ", uso único" : "")
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    private func applyState(animated: Bool) {
        let apply = {
            self.backgroundColor = self.selectedVisual
                ? AppTheme.accent.withAlphaComponent(0.14)
                : UIColor.white.withAlphaComponent(0.04)
            self.layer.borderColor = self.selectedVisual
                ? AppTheme.accent.withAlphaComponent(0.65).cgColor
                : AppTheme.hairline.cgColor
            self.checkView.alpha = self.selectedVisual ? 1 : 0
            self.titleLbl.textColor = self.selectedVisual ? AppTheme.readableAccent : AppTheme.primaryText
        }
        if animated {
            UIView.animate(withDuration: 0.22, delay: 0, options: [.curveEaseOut]) { apply() }
        } else {
            apply()
        }
    }

    @objc private func pressDown() {
        UIView.animate(withDuration: 0.08) { self.transform = CGAffineTransform(scaleX: 0.97, y: 0.97) }
    }
    @objc private func pressUp() {
        UIView.animate(withDuration: 0.12, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.4) {
            self.transform = .identity
        }
        onTap?()
    }
    @objc private func pressCancel() {
        UIView.animate(withDuration: 0.15) { self.transform = .identity }
    }
    @objc private func longPressed(_ gr: UILongPressGestureRecognizer) {
        if gr.state == .began {
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            onLongPress?()
        }
    }
}
