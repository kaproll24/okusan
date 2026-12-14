import UIKit

final class ReaderViewController: UIViewController, UIGestureRecognizerDelegate {
    private let book: Book
    private let engine: RSVPEngine
    private let startIndex: Int
    private var didSeek = false

    private let wordView = WordView()
    private var wordCenterY: NSLayoutConstraint!
    private let baseY: CGFloat = -40
    private let controls = UIStackView()
    private let hintLabel = UILabel()
    private let progress = UISlider()
    private let progressLabel = UILabel()
    private let wpmSlider = UISlider()
    private let wpmLabel = UILabel()
    private let playButton = UIButton(type: .system)
    private let backButton = UIButton(type: .system)
    private let fwdButton = UIButton(type: .system)

    private var offsetX: CGFloat = CGFloat(Store.offset)
    private var offsetY: CGFloat = CGFloat(Store.offsetY)
    private var statusHidden = false

    init(book: Book, words: [String], start: Int) {
        self.book = book
        self.startIndex = start
        engine = RSVPEngine(words: words)
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    override var prefersStatusBarHidden: Bool { return statusHidden }
    override var preferredStatusBarUpdateAnimation: UIStatusBarAnimation { return .fade }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = book.title
        navigationItem.rightBarButtonItem =
            UIBarButtonItem(title: "Aa", style: .plain, target: self, action: #selector(openSettings))
        // Çubuk gizlenince/gösterilince kelime yerinden oynamasın
        edgesForExtendedLayout = .all
        extendedLayoutIncludesOpaqueBars = true

        wordView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(wordView)
        wordView.xOffset = offsetX

        let tap = UITapGestureRecognizer(target: self, action: #selector(toggle))
        tap.delegate = self
        view.addGestureRecognizer(tap)
        let pan = UIPanGestureRecognizer(target: self, action: #selector(panned(_:)))
        pan.delegate = self
        view.addGestureRecognizer(pan)

        hintLabel.text = "Dokun: başlat / durdur   •   Sürükle: kelimeyi istediğin yere taşı"
        hintLabel.textAlignment = .center
        hintLabel.font = UIFont.systemFont(ofSize: 13)
        hintLabel.numberOfLines = 0

        progressLabel.textAlignment = .center
        progressLabel.font = UIFont.systemFont(ofSize: 14)

        progress.minimumValue = 0
        progress.maximumValue = Float(max(engine.words.count - 1, 1))
        progress.addTarget(self, action: #selector(progressChanged), for: .valueChanged)

        wpmSlider.minimumValue = 100
        wpmSlider.maximumValue = 1000
        wpmSlider.value = Float(Store.wpm)
        wpmSlider.addTarget(self, action: #selector(wpmChanged), for: .valueChanged)
        wpmLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 16, weight: .regular)
        wpmLabel.widthAnchor.constraint(equalToConstant: 90).isActive = true

        backButton.setTitle("−10", for: .normal)
        fwdButton.setTitle("+10", for: .normal)
        playButton.setTitle("▶︎", for: .normal)
        for b in [backButton, fwdButton, playButton] {
            b.titleLabel?.font = UIFont.systemFont(ofSize: 32, weight: .medium)
            b.heightAnchor.constraint(equalToConstant: 64).isActive = true
        }
        backButton.addTarget(self, action: #selector(skipBack), for: .touchUpInside)
        fwdButton.addTarget(self, action: #selector(skipForward), for: .touchUpInside)
        playButton.addTarget(self, action: #selector(toggle), for: .touchUpInside)

        let wpmRow = UIStackView(arrangedSubviews: [wpmLabel, wpmSlider])
        wpmRow.axis = .horizontal
        wpmRow.spacing = 12
        let buttonRow = UIStackView(arrangedSubviews: [backButton, playButton, fwdButton])
        buttonRow.axis = .horizontal
        buttonRow.distribution = .fillEqually

        for v in [hintLabel, progressLabel, progress, wpmRow, buttonRow] as [UIView] {
            controls.addArrangedSubview(v)
        }
        controls.axis = .vertical
        controls.spacing = 20
        controls.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(controls)

        wordCenterY = wordView.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: baseY + offsetY)
        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            wordView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            wordView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            wordView.heightAnchor.constraint(equalToConstant: 200),
            wordCenterY,
            controls.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 24),
            controls.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -24),
            controls.bottomAnchor.constraint(equalTo: g.bottomAnchor, constant: -20)
        ])

        engine.wpm = Store.wpm
        updateWPMLabel()
        applyTheme()

        engine.onWord = { [weak self] word, i in
            guard let self = self else { return }
            self.wordView.show(word)
            if !self.progress.isTracking { self.progress.value = Float(i) }
            self.progressLabel.text = "\(i + 1) / \(self.engine.words.count)"
        }
        engine.onFinish = { [weak self] in
            self?.applyPlayState(animated: true)
        }

        NotificationCenter.default.addObserver(self, selector: #selector(appResigned),
                                               name: UIApplication.willResignActiveNotification, object: nil)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        UIApplication.shared.isIdleTimerDisabled = true
        applyNavTheme()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if !didSeek {
            didSeek = true
            engine.seek(to: startIndex)
        }
        applyPlayState(animated: false)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        UIApplication.shared.isIdleTimerDisabled = false
        engine.pause()
        applyPlayState(animated: false)
        // Diğer ekranlar için çubuğu varsayılan koyu görünüme döndür
        if let nav = navigationController { Theme.style(nav) }
    }

    // MARK: - Tema

    private func applyNavTheme() {
        guard let nav = navigationController else { return }
        Theme.style(nav, bg: ReadingTheme.background, fg: ReadingTheme.baseText,
                    tint: ReadingTheme.tint, light: ReadingTheme.isLight)
    }

    private func applyTheme() {
        view.backgroundColor = ReadingTheme.background
        hintLabel.textColor = ReadingTheme.dim
        progressLabel.textColor = ReadingTheme.dim
        wpmLabel.textColor = ReadingTheme.baseText
        backButton.tintColor = ReadingTheme.baseText
        fwdButton.tintColor = ReadingTheme.baseText
        playButton.tintColor = ReadingTheme.tint
        for s in [progress, wpmSlider] {
            s.minimumTrackTintColor = ReadingTheme.tint
            s.maximumTrackTintColor = ReadingTheme.baseText.withAlphaComponent(0.25)
            s.thumbTintColor = ReadingTheme.baseText
        }
    }

    // MARK: - Durum

    private func saveProgress() {
        Library.shared.setProgress(id: book.id, index: engine.index)
    }

    private func applyPlayState(animated: Bool) {
        let playing = engine.isPlaying
        playButton.setTitle(playing ? "❚❚" : "▶︎", for: .normal)
        controls.isUserInteractionEnabled = !playing
        navigationController?.setNavigationBarHidden(playing, animated: animated)
        statusHidden = playing
        UIView.animate(withDuration: animated ? 0.25 : 0) {
            self.controls.alpha = playing ? 0 : 1
            self.setNeedsStatusBarAppearanceUpdate()
        }
        if !playing { saveProgress() }
    }

    @objc private func appResigned() {
        engine.pause()
        applyPlayState(animated: false)
    }

    @objc private func toggle() {
        engine.toggle()
        applyPlayState(animated: true)
    }

    // MARK: - Görünüm ayarları

    @objc private func openSettings() {
        let s = SettingsViewController()
        s.onChange = { [weak self] in self?.reloadAppearance() }
        let nav = UINavigationController(rootViewController: s)
        Theme.style(nav)
        present(nav, animated: true)
    }

    private func reloadAppearance() {
        offsetX = CGFloat(Store.offset)
        offsetY = CGFloat(Store.offsetY)
        wordView.xOffset = offsetX
        wordCenterY.constant = baseY + offsetY
        applyTheme()
        wordView.refresh()
    }

    // MARK: - Jestler

    @objc private func panned(_ g: UIPanGestureRecognizer) {
        let t = g.translation(in: view)
        g.setTranslation(.zero, in: view)
        let limitX = max(view.bounds.width / 2 - 60, 0)
        let limitY = max(view.bounds.height / 2 - 100, 0)
        offsetX = max(-limitX, min(limitX, offsetX + t.x))
        offsetY = max(-limitY, min(limitY, offsetY + t.y))
        wordView.xOffset = offsetX
        wordCenterY.constant = baseY + offsetY
        if g.state == .ended || g.state == .cancelled {
            Store.offset = Double(offsetX)
            Store.offsetY = Double(offsetY)
        }
    }

    // Slider/buton üzerindeki dokunuşları jestler almasın
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        var v: UIView? = touch.view
        while let x = v {
            if x is UIControl { return false }
            v = x.superview
        }
        return true
    }

    // MARK: - Kontroller

    @objc private func skipBack() { engine.seek(to: engine.index - 10) }
    @objc private func skipForward() { engine.seek(to: engine.index + 10) }

    @objc private func progressChanged() {
        engine.seek(to: Int(progress.value.rounded()))
    }

    @objc private func wpmChanged() {
        let v = Int((wpmSlider.value / 10).rounded()) * 10
        engine.wpm = v
        Store.wpm = v
        updateWPMLabel()
    }

    private func updateWPMLabel() {
        wpmLabel.text = "\(engine.wpm) wpm"
    }
}
