import UIKit

// MARK: - MissionMapView — pantalla de "elegir modo" (mapa de nodos).
// Reemplaza al antiguo ModeSelectionView y vive dentro del mismo
// contentContainerView que Login/Entorno/Operacion, por eso es UIView y
// no un UIViewController (asi hereda el header persistente con back/X
// y el reloj de countdown).
//
// Diseno:
// - Zigzag de nodos conectados por curvas con partícula viajera (identidad visual).
// - Header minimalista: solo título + status + acciones compactas (sin eyebrow,
//   sin subtítulo redundante, sin hint de scroll flotando).
// - Cada nodo trae su SF Symbol por categoría (pecho/drag/antena/holograma) en
//   vez del genérico "▸", y badge pequeño en los modos de "uso único".
// - Espaciado vertical reducido para que caben más modos sin scroll excesivo.

protocol MissionMapViewDelegate: AnyObject {
    func missionMapView(_ view: MissionMapView, didSelect mode: DavizinMode)
    func missionMapViewDidRequestRefresh(_ view: MissionMapView)
}

final class MissionMapView: UIView {
    weak var delegate: MissionMapViewDelegate?
    private var modes: [DavizinMode] = []
    private var nodeViews: [MissionNodeView] = []
    private let scrollView = UIScrollView()
    private let canvas = UIView()
    private var canvasHeight: CGFloat = 460
    private var connectionsDrawn = false
    private var canvasHeightConstraint: NSLayoutConstraint?
    private let modeStatusLabel = UILabel()
    private let syncButton = UIButton(type: .system)
    private let view3DButton = UIButton(type: .system)
    private let selectionHaptic = UISelectionFeedbackGenerator()

    // Espaciado compacto — antes 108px por modo, ahora ~88.
    private let nodeSize: CGFloat = 68
    private let verticalSpacing: CGFloat = 88
    private let topInset: CGFloat = 36

    private func generatePositions(count: Int) -> [CGPoint] {
        guard count > 0 else { return [] }
        var points: [CGPoint] = []
        for i in 0..<count {
            let side: CGFloat = i % 2 == 0 ? 0.30 : 0.60
            let y = (topInset + CGFloat(i) * verticalSpacing) / canvasHeight
            points.append(CGPoint(x: side, y: y))
        }
        return points
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    func setModes(_ modes: [DavizinMode], selected: DavizinMode?) {
        self.modes = modes
        nodeViews.forEach { $0.removeFromSuperview() }
        nodeViews.removeAll()
        canvas.layer.sublayers?.removeAll()
        connectionsDrawn = false
        // Altura justa para la cantidad real de modos (sin espacio sobrante).
        canvasHeight = max(260, topInset + CGFloat(modes.count) * verticalSpacing + 40)
        canvasHeightConstraint?.constant = canvasHeight
        scrollView.setContentOffset(.zero, animated: false)
        updateStatusLabel()
        buildNodes(selected: selected)
        setNeedsLayout()
    }

    func setSyncState(_ text: String, syncing: Bool = false) {
        modeStatusLabel.text = text
        syncButton.isEnabled = !syncing
        syncButton.configuration?.title = syncing ? "Actualizando…" : "Actualizar"
    }

    private func updateStatusLabel() {
        modeStatusLabel.text = modes.isEmpty
            ? "Sin modos disponibles"
            : "\(modes.count) modo\(modes.count == 1 ? "" : "s") disponibles"
    }

    private func configure() {
        backgroundColor = .clear
        translatesAutoresizingMaskIntoConstraints = false

        // Título — una sola línea limpia.
        let title = UILabel()
        title.text = "Elige tu modo"
        title.font = AppTheme.titleFont(24)
        title.textColor = AppTheme.primaryText
        title.textAlignment = .center

        modeStatusLabel.font = .systemFont(ofSize: 11, weight: .medium)
        modeStatusLabel.textColor = AppTheme.tertiaryText
        modeStatusLabel.textAlignment = .center
        modeStatusLabel.text = "Sincronizando modos..."

        // Acciones compactas en fila: refrescar + 3D (botones pequeños estilo pill).
        syncButton.configuration = Self.pillConfig(title: "Actualizar", icon: "arrow.clockwise", accent: false)
        syncButton.addTarget(self, action: #selector(refreshTapped), for: .touchUpInside)

        view3DButton.configuration = Self.pillConfig(title: "Ver 3D", icon: "cube.transparent", accent: true)
        view3DButton.addTarget(self, action: #selector(open3DTapped), for: .touchUpInside)

        let actionsRow = UIStackView(arrangedSubviews: [syncButton, view3DButton])
        actionsRow.axis = .horizontal
        actionsRow.spacing = 8
        actionsRow.alignment = .center

        let headerStack = UIStackView(arrangedSubviews: [title, modeStatusLabel, actionsRow])
        headerStack.axis = .vertical
        headerStack.spacing = 6
        headerStack.setCustomSpacing(10, after: modeStatusLabel)
        headerStack.alignment = .center
        headerStack.translatesAutoresizingMaskIntoConstraints = false

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.alwaysBounceVertical = true
        scrollView.isScrollEnabled = true
        canvas.translatesAutoresizingMaskIntoConstraints = false

        addSubview(headerStack)
        addSubview(scrollView)
        scrollView.addSubview(canvas)

        NSLayoutConstraint.activate([
            headerStack.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            headerStack.centerXAnchor.constraint(equalTo: centerXAnchor),
            headerStack.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 20),
            headerStack.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -20),

            scrollView.topAnchor.constraint(equalTo: headerStack.bottomAnchor, constant: 10),
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),

            canvas.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor),
            canvas.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor),
            canvas.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor),
            canvas.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor),
            canvas.widthAnchor.constraint(equalTo: scrollView.frameLayoutGuide.widthAnchor),
            canvas.heightAnchor.constraint(equalToConstant: canvasHeight)
        ])
        canvasHeightConstraint = canvas.constraints.first { $0.firstAttribute == .height }
        scrollView.delegate = self
    }

    private static func pillConfig(title: String, icon: String, accent: Bool) -> UIButton.Configuration {
        var config = UIButton.Configuration.plain()
        config.title = title
        config.image = UIImage(systemName: icon)
        config.imagePadding = 5
        config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
        config.cornerStyle = .capsule
        config.background.strokeWidth = 1
        config.background.strokeColor = accent
            ? AppTheme.accent.withAlphaComponent(0.55)
            : AppTheme.hairline
        config.background.backgroundColor = accent
            ? AppTheme.accent.withAlphaComponent(0.12)
            : UIColor.white.withAlphaComponent(0.03)
        config.baseForegroundColor = accent ? AppTheme.readableAccent : AppTheme.secondaryText
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attrs in
            var out = attrs
            out.font = .systemFont(ofSize: 11, weight: .bold)
            return out
        }
        return config
    }

    @objc private func refreshTapped() {
        selectionHaptic.selectionChanged()
        delegate?.missionMapViewDidRequestRefresh(self)
    }

    @objc private func open3DTapped() {
        selectionHaptic.selectionChanged()
        var responder: UIResponder? = self
        while let next = responder?.next {
            if let vc = next as? UIViewController {
                vc.present(Character3DViewController(), animated: true)
                return
            }
            responder = next
        }
    }

    private func buildNodes(selected: DavizinMode?) {
        for (index, mode) in modes.enumerated() {
            let node = MissionNodeView(mode: mode, index: index, size: nodeSize)
            node.onTap = { [weak self] in self?.selectNode(at: index) }
            if let selected = selected, selected.id == mode.id {
                node.setSelected(true)
            }
            canvas.addSubview(node)
            nodeViews.append(node)
        }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let w = canvas.bounds.width > 0 ? canvas.bounds.width : bounds.width
        guard w > 0, !nodeViews.isEmpty else { return }
        let positions = generatePositions(count: nodeViews.count)
        for (index, node) in nodeViews.enumerated() {
            let pos = positions[index]
            node.frame = CGRect(x: pos.x * w - nodeSize / 2, y: pos.y * canvasHeight, width: nodeSize, height: nodeSize)
        }
        if !connectionsDrawn && nodeViews.allSatisfy({ $0.frame != .zero }) {
            connectionsDrawn = true
            drawConnections()
        }
    }

    private func drawConnections() {
        guard nodeViews.count > 1 else { return }
        let container = CALayer()
        container.frame = canvas.bounds

        for i in 0..<(nodeViews.count - 1) {
            let start = nodeViews[i].center
            let end = nodeViews[i + 1].center
            let path = UIBezierPath()
            path.move(to: start)
            let control = CGPoint(x: (start.x + end.x) / 2, y: (start.y + end.y) / 2 - 24)
            path.addQuadCurve(to: end, controlPoint: control)

            // Línea base muy sutil (menos ruido visual que antes).
            let track = CAShapeLayer()
            track.path = path.cgPath
            track.strokeColor = AppTheme.hairline.cgColor
            track.fillColor = UIColor.clear.cgColor
            track.lineWidth = 1.5
            track.lineDashPattern = [2, 8]
            container.addSublayer(track)

            // Línea de acento más tenue.
            let flow = CAShapeLayer()
            flow.path = path.cgPath
            flow.strokeColor = AppTheme.accent.cgColor
            flow.fillColor = UIColor.clear.cgColor
            flow.lineWidth = 1.5
            flow.lineDashPattern = [2, 8]
            flow.opacity = 0.45
            container.addSublayer(flow)

            let dashAnim = CABasicAnimation(keyPath: "lineDashPhase")
            dashAnim.fromValue = 0
            dashAnim.toValue = -20
            dashAnim.duration = 1.8
            dashAnim.repeatCount = .infinity
            flow.add(dashAnim, forKey: "flow")

            // Partícula pequeña.
            let particle = CALayer()
            particle.backgroundColor = AppTheme.accentHot.cgColor
            particle.bounds = CGRect(x: 0, y: 0, width: 4, height: 4)
            particle.cornerRadius = 2
            particle.shadowColor = AppTheme.accentHot.cgColor
            particle.shadowRadius = 4
            particle.shadowOpacity = 0.9
            particle.shadowOffset = .zero
            container.addSublayer(particle)

            let travel = CAKeyframeAnimation(keyPath: "position")
            travel.path = path.cgPath
            travel.duration = 3.2
            travel.repeatCount = .infinity
            travel.beginTime = CACurrentMediaTime() + Double(i) * 0.5
            particle.add(travel, forKey: "travel")
        }
        canvas.layer.insertSublayer(container, at: 0)

        for node in nodeViews { node.startBreathing() }
    }

    private func selectNode(at index: Int) {
        selectionHaptic.selectionChanged()
        SoundService.shared.playClick()
        nodeViews.forEach { $0.setSelected(false) }
        nodeViews[index].setSelected(true)
        let mode = modes[index]
        modeStatusLabel.text = "\(index + 1)/\(modes.count) · \(mode.displayName)"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self = self else { return }
            self.delegate?.missionMapView(self, didSelect: mode)
        }
    }
}

// MARK: - Nodo individual del mapa

final class MissionNodeView: UIView {
    var onTap: (() -> Void)?
    private let mode: DavizinMode
    private let iconView = UIImageView()
    private let nameLabel = UILabel()
    private let oneTimeBadge = UIView()

    init(mode: DavizinMode, index: Int, size: CGFloat = 68) {
        self.mode = mode
        super.init(frame: .zero)
        backgroundColor = AppTheme.card
        layer.cornerRadius = size / 2
        layer.borderWidth = 2
        layer.borderColor = AppTheme.hairlineStrong.cgColor
        isUserInteractionEnabled = true

        iconView.image = UIImage(systemName: Self.iconName(for: mode))
        iconView.tintColor = AppTheme.accent
        iconView.contentMode = .scaleAspectFit
        iconView.preferredSymbolConfiguration = UIImage.SymbolConfiguration(pointSize: 20, weight: .semibold)
        iconView.translatesAutoresizingMaskIntoConstraints = false

        nameLabel.text = mode.displayName
        nameLabel.font = .systemFont(ofSize: 9.5, weight: .heavy)
        nameLabel.textColor = AppTheme.primaryText
        nameLabel.textAlignment = .center
        nameLabel.numberOfLines = 1
        nameLabel.adjustsFontSizeToFitWidth = true
        nameLabel.minimumScaleFactor = 0.75
        nameLabel.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [iconView, nameLabel])
        stack.axis = .vertical
        stack.spacing = 2
        stack.alignment = .center
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)

        // Badge "1×" para modos de uso único.
        oneTimeBadge.backgroundColor = AppTheme.failure
        oneTimeBadge.layer.cornerRadius = 6
        oneTimeBadge.layer.masksToBounds = true
        oneTimeBadge.isHidden = !mode.oneTime
        oneTimeBadge.translatesAutoresizingMaskIntoConstraints = false
        let badgeText = UILabel()
        badgeText.text = "1×"
        badgeText.font = .systemFont(ofSize: 8, weight: .heavy)
        badgeText.textColor = .white
        badgeText.textAlignment = .center
        badgeText.translatesAutoresizingMaskIntoConstraints = false
        oneTimeBadge.addSubview(badgeText)
        addSubview(oneTimeBadge)

        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 22),
            iconView.heightAnchor.constraint(equalToConstant: 22),
            nameLabel.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -8),

            oneTimeBadge.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            oneTimeBadge.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -2),
            oneTimeBadge.widthAnchor.constraint(equalToConstant: 18),
            oneTimeBadge.heightAnchor.constraint(equalToConstant: 12),
            badgeText.centerXAnchor.constraint(equalTo: oneTimeBadge.centerXAnchor),
            badgeText.centerYAnchor.constraint(equalTo: oneTimeBadge.centerYAnchor)
        ])

        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped))
        addGestureRecognizer(tap)

        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityLabel = mode.displayName + (mode.oneTime ? ", uso único" : "")

        alpha = 0
        transform = CGAffineTransform(scaleX: 0.7, y: 0.7)
        UIView.animate(withDuration: 0.4, delay: Double(index) * 0.06,
                       usingSpringWithDamping: 0.85, initialSpringVelocity: 0.3,
                       options: [.curveEaseOut]) {
            self.alpha = 1
            self.transform = .identity
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    @objc private func tapped() {
        UIView.animate(withDuration: 0.1, animations: { self.transform = CGAffineTransform(scaleX: 0.92, y: 0.92) }) { _ in
            UIView.animate(withDuration: 0.12, delay: 0, usingSpringWithDamping: 0.7, initialSpringVelocity: 0.4) {
                self.transform = .identity
            }
        }
        onTap?()
    }

    func setSelected(_ selected: Bool) {
        UIView.animate(withDuration: 0.25) {
            self.layer.borderColor = (selected ? AppTheme.accent : AppTheme.hairlineStrong).cgColor
            self.layer.shadowColor = AppTheme.accent.cgColor
            self.layer.shadowOpacity = selected ? 0.45 : 0
            self.layer.shadowRadius = 18
            self.layer.shadowOffset = .zero
            self.backgroundColor = selected
                ? AppTheme.accent.withAlphaComponent(0.10)
                : AppTheme.card
        }
    }

    func startBreathing() {
        let pulse = CABasicAnimation(keyPath: "shadowOpacity")
        pulse.fromValue = 0.0
        pulse.toValue = 0.14
        pulse.duration = 2.0
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.beginTime = CACurrentMediaTime() + 0.8
        layer.shadowColor = AppTheme.accent.cgColor
        layer.shadowRadius = 12
        layer.shadowOffset = .zero
        layer.add(pulse, forKey: "breathe")
    }

    /// Mapa de categoría → SF Symbol para que cada nodo tenga identidad
    /// visual propia en vez del genérico "▸" de la versión anterior.
    private static func iconName(for mode: DavizinMode) -> String {
        let id = mode.id.lowercased()
        if id.contains("holo") || id.contains("ff-normal") { return "sparkles" }
        if id.contains("antena") { return "antenna.radiowaves.left.and.right" }
        if id.contains("drag") { return "hand.draw.fill" }
        if id.contains("pecho") { return "figure.arms.open" }
        if id.contains("cuello") { return "figure.walk" }
        if mode.accessTier == "pro" { return "lock.shield.fill" }
        return "bolt.fill"
    }
}

extension MissionMapView: UIScrollViewDelegate {
    func scrollViewDidScroll(_ scrollView: UIScrollView) {}
}
