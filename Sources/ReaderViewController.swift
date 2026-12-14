import UIKit

final class ReaderViewController: UIViewController {
    private let engine: RSVPEngine
    private let wordView = WordView()
    private let progress = UISlider()
    private let progressLabel = UILabel()
    private let wpmSlider = UISlider()
    private let wpmLabel = UILabel()
    private let playButton = UIButton(type: .system)
    private let backButton = UIButton(type: .system)
    private let fwdButton = UIButton(type: .system)
    private let accent = UIColor(red: 1, green: 0.27, blue: 0.27, alpha: 1)

    init(text: String) {
        engine = RSVPEngine(text: text)
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        wordView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(wordView)
        wordView.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(toggle)))

        progressLabel.textColor = UIColor(white: 0.6, alpha: 1)
        progressLabel.textAlignment = .center
        progressLabel.font = UIFont.systemFont(ofSize: 14)

        progress.minimumValue = 0
        progress.maximumValue = Float(max(engine.words.count - 1, 1))
        progress.tintColor = accent
        progress.addTarget(self, action: #selector(progressChanged), for: .valueChanged)

        wpmSlider.minimumValue = 100
        wpmSlider.maximumValue = 1000
        wpmSlider.tintColor = accent
        wpmSlider.value = Float(Store.wpm)
        wpmSlider.addTarget(self, action: #selector(wpmChanged), for: .valueChanged)
        wpmLabel.textColor = .white
        wpmLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 16, weight: .regular)
        wpmLabel.setContentHuggingPriority(.required, for: .horizontal)
        wpmLabel.widthAnchor.constraint(equalToConstant: 90).isActive = true

        backButton.setTitle("−10", for: .normal)
        fwdButton.setTitle("+10", for: .normal)
        playButton.setTitle("▶︎", for: .normal)
        for b in [backButton, fwdButton, playButton] {
            b.titleLabel?.font = UIFont.systemFont(ofSize: 32, weight: .medium)
            b.tintColor = .white
            b.heightAnchor.constraint(equalToConstant: 64).isActive = true
        }
        playButton.tintColor = accent
        backButton.addTarget(self, action: #selector(skipBack), for: .touchUpInside)
        fwdButton.addTarget(self, action: #selector(skipForward), for: .touchUpInside)
        playButton.addTarget(self, action: #selector(toggle), for: .touchUpInside)

        let wpmRow = UIStackView(arrangedSubviews: [wpmLabel, wpmSlider])
        wpmRow.axis = .horizontal
        wpmRow.spacing = 12
        let buttonRow = UIStackView(arrangedSubviews: [backButton, playButton, fwdButton])
        buttonRow.axis = .horizontal
        buttonRow.distribution = .fillEqually

        let stack = UIStackView(arrangedSubviews: [progressLabel, progress, wpmRow, buttonRow])
        stack.axis = .vertical
        stack.spacing = 20
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            wordView.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            wordView.trailingAnchor.constraint(equalTo: g.trailingAnchor),
            wordView.heightAnchor.constraint(equalToConstant: 140),
            wordView.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -60),
            stack.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -24),
            stack.bottomAnchor.constraint(equalTo: g.bottomAnchor, constant: -20)
        ])

        engine.wpm = Store.wpm
        updateWPMLabel()
        engine.onWord = { [weak self] word, i in
            guard let self = self else { return }
            self.wordView.show(word)
            if !self.progress.isTracking { self.progress.value = Float(i) }
            self.progressLabel.text = "\(i + 1) / \(self.engine.words.count)"
        }
        engine.onFinish = { [weak self] in
            Store.index = 0
            self?.updatePlayButton()
        }

        NotificationCenter.default.addObserver(self, selector: #selector(appResigned),
                                               name: UIApplication.willResignActiveNotification, object: nil)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        engine.seek(to: Store.index)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        UIApplication.shared.isIdleTimerDisabled = true
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        UIApplication.shared.isIdleTimerDisabled = false
        engine.pause()
        updatePlayButton()
        Store.index = engine.index
    }

    @objc private func appResigned() {
        engine.pause()
        updatePlayButton()
        Store.index = engine.index
    }

    @objc private func toggle() {
        engine.toggle()
        updatePlayButton()
        if !engine.isPlaying { Store.index = engine.index }
    }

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

    private func updatePlayButton() {
        playButton.setTitle(engine.isPlaying ? "❚❚" : "▶︎", for: .normal)
    }
}
