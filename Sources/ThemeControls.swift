import UIKit

enum SwatchKind {
    case theme(UIColor, UIColor)   // arka plan, yazı rengi ("A" harfiyle gösterilir)
    case solid(UIColor)
    case rainbow                   // özel renk
    case none                      // renk yok
}

/// Daire şeklinde renk düğmesi; seçiliyken kırmızı halka çıkar
final class SwatchButton: UIControl {
    private let gradient = CAGradientLayer()
    private let slash = CAShapeLayer()

    var isOn = false { didSet { updateRing() } }

    init(kind: SwatchKind) {
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: 34).isActive = true
        heightAnchor.constraint(equalToConstant: 34).isActive = true
        layer.cornerRadius = 17
        layer.masksToBounds = true

        switch kind {
        case .theme(let bg, let fg):
            backgroundColor = bg
            let l = UILabel()
            l.translatesAutoresizingMaskIntoConstraints = false
            l.text = "A"
            l.textColor = fg
            l.font = UIFont.systemFont(ofSize: 15, weight: .bold)
            addSubview(l)
            l.centerXAnchor.constraint(equalTo: centerXAnchor).isActive = true
            l.centerYAnchor.constraint(equalTo: centerYAnchor).isActive = true
        case .solid(let c):
            backgroundColor = c
        case .rainbow:
            gradient.colors = [UIColor.red, UIColor.yellow, UIColor.green, UIColor.cyan, UIColor.blue, UIColor.magenta]
                .map { $0.cgColor }
            gradient.startPoint = CGPoint(x: 0, y: 0)
            gradient.endPoint = CGPoint(x: 1, y: 1)
            layer.addSublayer(gradient)
        case .none:
            backgroundColor = UIColor(white: 0.18, alpha: 1)
            slash.strokeColor = UIColor(red: 1, green: 0.3, blue: 0.3, alpha: 1).cgColor
            slash.lineWidth = 2.5
            slash.fillColor = nil
            layer.addSublayer(slash)
        }
        updateRing()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradient.frame = bounds
        let p = CGMutablePath()
        p.move(to: CGPoint(x: 7, y: bounds.height - 7))
        p.addLine(to: CGPoint(x: bounds.width - 7, y: 7))
        slash.path = p
    }

    private func updateRing() {
        layer.borderWidth = isOn ? 3 : 1
        layer.borderColor = isOn ? Theme.accent.cgColor : UIColor(white: 0.45, alpha: 1).cgColor
    }
}

/// Satırlara dizilmiş daire düğmeleri
final class SwatchGrid: UIView {
    var onSelect: ((Int) -> Void)?
    private var buttons: [SwatchButton] = []

    var selectedIndex: Int = -1 {
        didSet {
            for (i, b) in buttons.enumerated() { b.isOn = (i == selectedIndex) }
        }
    }

    init(kinds: [SwatchKind], perRow: Int) {
        super.init(frame: .zero)
        let outer = UIStackView()
        outer.axis = .vertical
        outer.spacing = 12
        outer.translatesAutoresizingMaskIntoConstraints = false
        addSubview(outer)
        NSLayoutConstraint.activate([
            outer.topAnchor.constraint(equalTo: topAnchor),
            outer.bottomAnchor.constraint(equalTo: bottomAnchor),
            outer.leadingAnchor.constraint(equalTo: leadingAnchor),
            outer.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])

        var start = 0
        while start < kinds.count {
            var row: [UIView] = []
            for k in kinds[start..<min(start + perRow, kinds.count)] {
                let b = SwatchButton(kind: k)
                b.tag = buttons.count
                b.addTarget(self, action: #selector(tapped(_:)), for: .touchUpInside)
                buttons.append(b)
                row.append(b)
            }
            row.append(UIView())   // boşluk: daireler sola yaslı kalsın
            let rs = UIStackView(arrangedSubviews: row)
            rs.axis = .horizontal
            rs.spacing = 10
            rs.alignment = .center
            outer.addArrangedSubview(rs)
            start += perRow
        }
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    @objc private func tapped(_ b: SwatchButton) {
        selectedIndex = b.tag
        onSelect?(b.tag)
    }
}

/// Renk geçişli kaydırıcı (ton / doygunluk / parlaklık seçimi için)
final class ColorSlider: UIControl {
    private let gradient = CAGradientLayer()
    private let thumb = UIView()
    private let thumbSize: CGFloat = 28

    /// 0...1
    var value: CGFloat = 0 {
        didSet {
            value = min(max(value, 0), 1)
            setNeedsLayout()
        }
    }
    var colors: [UIColor] = [] {
        didSet {
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            gradient.colors = colors.map { $0.cgColor }
            CATransaction.commit()
        }
    }
    var thumbColor: UIColor = .white {
        didSet { thumb.backgroundColor = thumbColor }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        setup()
    }
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        gradient.startPoint = CGPoint(x: 0, y: 0.5)
        gradient.endPoint = CGPoint(x: 1, y: 0.5)
        gradient.cornerRadius = 8
        layer.addSublayer(gradient)

        thumb.frame = CGRect(x: 0, y: 0, width: thumbSize, height: thumbSize)
        thumb.layer.cornerRadius = thumbSize / 2
        thumb.layer.borderWidth = 3
        thumb.layer.borderColor = UIColor.white.cgColor
        thumb.layer.shadowColor = UIColor.black.cgColor
        thumb.layer.shadowOpacity = 0.5
        thumb.layer.shadowRadius = 2
        thumb.layer.shadowOffset = CGSize(width: 0, height: 1)
        thumb.backgroundColor = thumbColor
        thumb.isUserInteractionEnabled = false
        addSubview(thumb)
    }

    override var intrinsicContentSize: CGSize {
        return CGSize(width: UIView.noIntrinsicMetric, height: 36)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        gradient.frame = CGRect(x: 0, y: bounds.midY - 8, width: bounds.width, height: 16)
        CATransaction.commit()
        thumb.center = CGPoint(x: thumbSize / 2 + value * (bounds.width - thumbSize), y: bounds.midY)
    }

    override func beginTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        update(touch)
        return true
    }

    override func continueTracking(_ touch: UITouch, with event: UIEvent?) -> Bool {
        update(touch)
        return true
    }

    private func update(_ touch: UITouch) {
        let x = touch.location(in: self).x
        let usable = max(bounds.width - thumbSize, 1)
        value = (x - thumbSize / 2) / usable
        sendActions(for: .valueChanged)
    }
}
