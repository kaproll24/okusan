import UIKit

final class WordView: UIView {
    private let leftLabel = UILabel()
    private let centerLabel = UILabel()
    private let rightLabel = UILabel()
    private var centerXConstraint: NSLayoutConstraint!
    private var current = ""
    private var lastWidth: CGFloat = 0

    private var baseSize: CGFloat {
        let b: CGFloat = UIDevice.current.userInterfaceIdiom == .pad ? 72 : 48
        return b * CGFloat(Store.sizeScale)
    }

    // Kelimenin yatay kaydırma miktarı (parmakla ayarlanır)
    var xOffset: CGFloat = 0 {
        didSet {
            centerXConstraint.constant = xOffset
            refresh()
        }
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
        for l in [leftLabel, centerLabel, rightLabel] {
            l.translatesAutoresizingMaskIntoConstraints = false
            l.font = Appearance.font(size: baseSize)
            addSubview(l)
        }
        leftLabel.textAlignment = .right
        applyColors()

        centerXConstraint = centerLabel.centerXAnchor.constraint(equalTo: centerXAnchor)
        NSLayoutConstraint.activate([
            centerXConstraint,
            centerLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            leftLabel.trailingAnchor.constraint(equalTo: centerLabel.leadingAnchor),
            leftLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            rightLabel.leadingAnchor.constraint(equalTo: centerLabel.trailingAnchor),
            rightLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.width != lastWidth {
            lastWidth = bounds.width
            refresh()
        }
    }

    static func orpIndex(_ n: Int) -> Int {
        switch n {
        case 0...1: return 0
        case 2...5: return 1
        case 6...9: return 2
        case 10...13: return 3
        default: return 4
        }
    }

    private func width(_ s: String, _ size: CGFloat) -> CGFloat {
        return (s as NSString).size(withAttributes: [.font: Appearance.font(size: size)]).width
    }

    private func applyColors() {
        leftLabel.textColor = ReadingTheme.text
        rightLabel.textColor = ReadingTheme.text
        centerLabel.textColor = ReadingTheme.highlight
    }

    /// Yazı tipi / boyut / renk ayarı değişince aynı kelimeyi yeniden çiz
    func refresh() {
        applyColors()
        if !current.isEmpty { show(current) }
    }

    func show(_ word: String) {
        current = word
        let chars = Array(word)
        guard !chars.isEmpty else { return }
        let base = baseSize
        let o = min(WordView.orpIndex(chars.count), chars.count - 1)
        let l = String(chars[0..<o])
        let c = String(chars[o])
        let r = String(chars[(o + 1)...])

        var size = base
        if bounds.width > 0 {
            let wc = width(c, base) / 2
            let leftSpace = bounds.width / 2 + xOffset - 12
            let rightSpace = bounds.width / 2 - xOffset - 12
            let needL = width(l, base) + wc
            let needR = width(r, base) + wc
            let scale = min(1, leftSpace / needL, rightSpace / needR)
            size = max(base * scale, 14)
        }
        let font = Appearance.font(size: size)
        leftLabel.font = font
        centerLabel.font = font
        rightLabel.font = font
        leftLabel.text = l
        centerLabel.text = c
        rightLabel.text = r
    }
}
