import UIKit

final class WordView: UIView {
    private let leftLabel = UILabel()
    private let centerLabel = UILabel()
    private let rightLabel = UILabel()
    private let accent = UIColor(red: 1, green: 0.27, blue: 0.27, alpha: 1)

    var baseSize: CGFloat = UIDevice.current.userInterfaceIdiom == .pad ? 72 : 48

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
            l.textColor = .white
            l.font = UIFont.systemFont(ofSize: baseSize, weight: .medium)
            addSubview(l)
        }
        centerLabel.textColor = accent
        leftLabel.textAlignment = .right

        NSLayoutConstraint.activate([
            centerLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            centerLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            leftLabel.trailingAnchor.constraint(equalTo: centerLabel.leadingAnchor),
            leftLabel.centerYAnchor.constraint(equalTo: centerYAnchor),
            rightLabel.leadingAnchor.constraint(equalTo: centerLabel.trailingAnchor),
            rightLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])

        for top in [true, false] {
            let g = UIView()
            g.translatesAutoresizingMaskIntoConstraints = false
            g.backgroundColor = UIColor(white: 0.4, alpha: 1)
            addSubview(g)
            NSLayoutConstraint.activate([
                g.widthAnchor.constraint(equalToConstant: 2),
                g.heightAnchor.constraint(equalToConstant: 14),
                g.centerXAnchor.constraint(equalTo: centerXAnchor),
                top ? g.topAnchor.constraint(equalTo: topAnchor)
                    : g.bottomAnchor.constraint(equalTo: bottomAnchor)
            ])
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
        let f = UIFont.systemFont(ofSize: size, weight: .medium)
        return (s as NSString).size(withAttributes: [.font: f]).width
    }

    func show(_ word: String) {
        let chars = Array(word)
        guard !chars.isEmpty else { return }
        let o = min(WordView.orpIndex(chars.count), chars.count - 1)
        let l = String(chars[0..<o])
        let c = String(chars[o])
        let r = String(chars[(o + 1)...])

        var size = baseSize
        if bounds.width > 0 {
            let avail = bounds.width / 2 - 16
            let need = max(width(l, baseSize) + width(c, baseSize) / 2,
                           width(r, baseSize) + width(c, baseSize) / 2)
            if need > avail { size = max(baseSize * avail / need, 16) }
        }
        let font = UIFont.systemFont(ofSize: size, weight: .medium)
        leftLabel.font = font
        centerLabel.font = font
        rightLabel.font = font
        leftLabel.text = l
        centerLabel.text = c
        rightLabel.text = r
    }
}
