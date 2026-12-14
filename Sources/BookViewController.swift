import UIKit

final class ChunkCell: UITableViewCell {
    let caption = UILabel()
    let body = UITextView()
    var onTap: ((Int) -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        backgroundColor = .black
        selectionStyle = .none

        caption.translatesAutoresizingMaskIntoConstraints = false
        caption.font = UIFont.systemFont(ofSize: 11)
        caption.textColor = UIColor(white: 0.4, alpha: 1)

        body.translatesAutoresizingMaskIntoConstraints = false
        body.isEditable = false
        body.isScrollEnabled = false
        body.isSelectable = false
        body.isUserInteractionEnabled = false
        body.backgroundColor = .clear
        body.textContainerInset = .zero
        body.textContainer.lineFragmentPadding = 0

        contentView.addSubview(caption)
        contentView.addSubview(body)
        NSLayoutConstraint.activate([
            caption.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 12),
            caption.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            caption.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            body.topAnchor.constraint(equalTo: caption.bottomAnchor, constant: 4),
            body.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            body.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            body.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -12)
        ])
        contentView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped(_:))))
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    @objc private func tapped(_ g: UITapGestureRecognizer) {
        let p = g.location(in: body)
        guard let pos = body.closestPosition(to: p) else { return }
        onTap?(body.offset(from: body.beginningOfDocument, to: pos))
    }
}

/// Kitabın tamamında gezinip okumaya başlanacak kelimeyi seçme ekranı
final class BookViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    private let book: Book
    private let words: [String]
    private let chunkSize = 120
    private var selected: Int

    private let table = UITableView(frame: .zero, style: .plain)
    private let slider = UISlider()
    private let infoLabel = UILabel()
    private let startButton = UIButton(type: .system)
    private var lastWidth: CGFloat = 0

    private var chunkCount: Int { return max(1, (words.count + chunkSize - 1) / chunkSize) }
    private var textFont: UIFont {
        return UIFont.systemFont(ofSize: UIDevice.current.userInterfaceIdiom == .pad ? 22 : 19)
    }

    init(book: Book, words: [String]) {
        self.book = book
        self.words = words
        self.selected = min(max(book.lastIndex, 0), max(words.count - 1, 0))
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = book.title
        view.backgroundColor = .black
        navigationItem.backBarButtonItem = UIBarButtonItem(title: "Kitap", style: .plain, target: nil, action: nil)

        table.translatesAutoresizingMaskIntoConstraints = false
        table.backgroundColor = .black
        table.separatorStyle = .none
        table.dataSource = self
        table.delegate = self
        table.rowHeight = UITableView.automaticDimension
        table.estimatedRowHeight = 300
        table.register(ChunkCell.self, forCellReuseIdentifier: "chunk")
        view.addSubview(table)

        let bar = UIView()
        bar.translatesAutoresizingMaskIntoConstraints = false
        bar.backgroundColor = UIColor(white: 0.1, alpha: 1)
        view.addSubview(bar)

        infoLabel.textColor = UIColor(white: 0.6, alpha: 1)
        infoLabel.font = UIFont.systemFont(ofSize: 13)
        infoLabel.textAlignment = .center

        slider.minimumValue = 0
        slider.maximumValue = Float(max(chunkCount - 1, 1))
        slider.tintColor = Theme.accent
        slider.addTarget(self, action: #selector(sliderChanged), for: .valueChanged)

        startButton.backgroundColor = Theme.accent
        startButton.tintColor = .white
        startButton.titleLabel?.font = UIFont.systemFont(ofSize: 18, weight: .semibold)
        startButton.layer.cornerRadius = 12
        startButton.heightAnchor.constraint(equalToConstant: 50).isActive = true
        startButton.addTarget(self, action: #selector(startTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [infoLabel, slider, startButton])
        stack.axis = .vertical
        stack.spacing = 10
        stack.translatesAutoresizingMaskIntoConstraints = false
        bar.addSubview(stack)

        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            table.topAnchor.constraint(equalTo: g.topAnchor),
            table.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: g.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: bar.topAnchor),
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bar.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            stack.topAnchor.constraint(equalTo: bar.topAnchor, constant: 10),
            stack.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -16),
            stack.bottomAnchor.constraint(equalTo: g.bottomAnchor, constant: -10)
        ])

        updateStartTitle()
        Library.shared.setProgress(id: book.id, index: selected)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // Okuma ekranından dönünce kaldığın kelimeyi göster
        if let b = Library.shared.book(id: book.id) {
            setSelected(min(max(b.lastIndex, 0), max(words.count - 1, 0)), scroll: true)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if table.bounds.width != lastWidth, table.bounds.width > 0 {
            lastWidth = table.bounds.width
            // Satır yüksekliği tahmini: ilk parçanın gerçek yüksekliği
            let w = table.bounds.width - 32
            let r = chunkText(0).boundingRect(with: CGSize(width: w, height: .greatestFiniteMagnitude),
                                              options: [.usesLineFragmentOrigin, .usesFontLeading], context: nil)
            table.estimatedRowHeight = ceil(r.height) + 40
        }
    }

    // MARK: - Metin parçaları

    private func chunkText(_ row: Int) -> NSAttributedString {
        let start = row * chunkSize
        let end = min(start + chunkSize, words.count)
        let para = NSMutableParagraphStyle()
        para.lineSpacing = 5
        let base: [NSAttributedString.Key: Any] = [
            .font: textFont,
            .foregroundColor: UIColor(white: 0.85, alpha: 1),
            .paragraphStyle: para
        ]
        let s = NSMutableAttributedString()
        guard start < end else { return s }
        for i in start..<end {
            var attrs = base
            if i == selected {
                attrs[.backgroundColor] = Theme.accent
                attrs[.foregroundColor] = UIColor.white
            }
            s.append(NSAttributedString(string: words[i], attributes: attrs))
            if i < end - 1 { s.append(NSAttributedString(string: " ", attributes: base)) }
        }
        return s
    }

    private func wordIndex(row: Int, utf16Offset off: Int) -> Int {
        let start = row * chunkSize
        let end = min(start + chunkSize, words.count)
        var acc = 0
        var i = start
        while i < end {
            let len = words[i].utf16.count
            if off <= acc + len { return i }
            acc += len + 1
            i += 1
        }
        return max(end - 1, start)
    }

    // MARK: - Seçim

    private func setSelected(_ idx: Int, scroll: Bool) {
        selected = idx
        updateStartTitle()
        table.reloadData()
        if scroll {
            let row = min(selected / chunkSize, chunkCount - 1)
            DispatchQueue.main.async {
                self.table.scrollToRow(at: IndexPath(row: row, section: 0), at: .top, animated: false)
                self.updateInfo()
            }
        }
    }

    private func updateStartTitle() {
        let pct = words.count > 1 ? Int((Double(selected) / Double(words.count - 1) * 100).rounded()) : 0
        startButton.setTitle("▶︎  Buradan oku  (kelime \(selected + 1), %\(pct))", for: .normal)
    }

    private func updateInfo() {
        guard let row = table.indexPathsForVisibleRows?.first?.row else { return }
        let first = row * chunkSize
        let pct = words.count > 0 ? Int((Double(first) / Double(words.count) * 100).rounded()) : 0
        infoLabel.text = "Gösterilen: %\(pct)   •   toplam \(words.count) kelime   •   okumak istediğin kelimeye dokun"
        if !slider.isTracking { slider.value = Float(row) }
    }

    @objc private func sliderChanged() {
        let row = min(max(Int(slider.value.rounded()), 0), chunkCount - 1)
        table.scrollToRow(at: IndexPath(row: row, section: 0), at: .top, animated: false)
    }

    @objc private func startTapped() {
        let vc = ReaderViewController(book: book, words: words, start: selected)
        navigationController?.pushViewController(vc, animated: true)
    }

    // MARK: - Tablo

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return chunkCount
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "chunk", for: indexPath) as! ChunkCell
        let row = indexPath.row
        cell.caption.text = "kelime \(row * chunkSize + 1)"
        cell.body.attributedText = chunkText(row)
        cell.onTap = { [weak self] off in
            guard let self = self else { return }
            let idx = self.wordIndex(row: row, utf16Offset: off)
            self.setSelected(idx, scroll: false)
        }
        return cell
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        updateInfo()
    }
}
