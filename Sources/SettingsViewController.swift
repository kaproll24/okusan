import UIKit

/// Tema, renkler, yazı tipi, kalınlık ve boyut ayarları (üstte canlı önizleme)
final class SettingsViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    var onChange: (() -> Void)?

    private let previewBox = UIView()
    private let preview = WordView()
    private let sample = ["okuyucu", "hızlıca", "Kitaplık", "dikkat", "İstanbul", "çalışkanlık"]
    private var sampleIndex = 0
    private let table = UITableView(frame: .zero, style: .grouped)
    private let families = Appearance.families

    // Tema
    private let themeGrid = SwatchGrid(
        kinds: ReadingTheme.presets.map { SwatchKind.theme($0.bg, $0.fg) } + [SwatchKind.rainbow], perRow: 7)
    private let targetControl = UISegmentedControl(items: ["Arka plan", "Yazı rengi"])
    private let hueSlider = ColorSlider()
    private let satSlider = ColorSlider()
    private let briSlider = ColorSlider()
    private let hexLabel = UILabel()
    private var hsb: (h: CGFloat, s: CGFloat, b: CGFloat) = (0, 0, 0)
    private let opacitySlider = UISlider()
    private let opacityValue = UILabel()

    // Vurgu harfi
    private let highlightGrid = SwatchGrid(
        kinds: ReadingTheme.highlightColors.map { SwatchKind.solid($0.color) } + [SwatchKind.none], perRow: 7)

    // Yazı
    private let weightControl = UISegmentedControl(items: Appearance.weights.map { $0.name })
    private let sizeSlider = UISlider()

    private lazy var themeCell = makeCell(themeBlock())
    private lazy var customCell = makeCell(customBlock())
    private lazy var opacityCell = makeCell(opacityBlock())
    private lazy var highlightCell = makeCell(highlightGrid)
    private lazy var weightCell = makeCell(weightBlock())
    private lazy var sizeCell = makeCell(sizeBlock())
    private lazy var resetCell = makeCell(resetBlock())

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Görünüm"
        view.backgroundColor = .black
        navigationItem.rightBarButtonItem =
            UIBarButtonItem(title: "Bitti", style: .done, target: self, action: #selector(done))

        previewBox.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(previewBox)
        preview.translatesAutoresizingMaskIntoConstraints = false
        previewBox.addSubview(preview)
        preview.show(sample[0])
        previewBox.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(nextSample)))

        table.translatesAutoresizingMaskIntoConstraints = false
        table.backgroundColor = .black
        table.separatorColor = UIColor(white: 0.2, alpha: 1)
        table.dataSource = self
        table.delegate = self
        table.rowHeight = UITableView.automaticDimension
        table.estimatedRowHeight = 60
        table.keyboardDismissMode = .onDrag
        view.addSubview(table)

        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            previewBox.topAnchor.constraint(equalTo: g.topAnchor),
            previewBox.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            previewBox.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            previewBox.heightAnchor.constraint(equalToConstant: 150),
            preview.leadingAnchor.constraint(equalTo: previewBox.leadingAnchor),
            preview.trailingAnchor.constraint(equalTo: previewBox.trailingAnchor),
            preview.centerYAnchor.constraint(equalTo: previewBox.centerYAnchor),
            preview.heightAnchor.constraint(equalToConstant: 140),
            table.topAnchor.constraint(equalTo: previewBox.bottomAnchor),
            table.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        wireControls()
        syncFromStore()
    }

    // MARK: - Bloklar

    private func caption(_ text: String) -> UILabel {
        let l = UILabel()
        l.text = text
        l.textColor = UIColor(white: 0.6, alpha: 1)
        l.font = UIFont.systemFont(ofSize: 13)
        return l
    }

    private func vstack(_ views: [UIView], spacing: CGFloat = 10) -> UIStackView {
        let s = UIStackView(arrangedSubviews: views)
        s.axis = .vertical
        s.spacing = spacing
        return s
    }

    private func themeBlock() -> UIView { return themeGrid }

    private func customBlock() -> UIView {
        targetControl.tintColor = Theme.accent
        hexLabel.textColor = UIColor(white: 0.6, alpha: 1)
        hexLabel.font = UIFont.monospacedDigitSystemFont(ofSize: 13, weight: .regular)
        hexLabel.textAlignment = .right
        return vstack([targetControl,
                       caption("Ton"), hueSlider,
                       caption("Doygunluk"), satSlider,
                       caption("Parlaklık"), briSlider,
                       hexLabel], spacing: 6)
    }

    private func opacityBlock() -> UIView {
        opacitySlider.minimumValue = 0.15
        opacitySlider.maximumValue = 1.0
        opacitySlider.tintColor = Theme.accent
        opacityValue.textColor = .white
        opacityValue.font = UIFont.monospacedDigitSystemFont(ofSize: 14, weight: .regular)
        opacityValue.textAlignment = .right
        let top = UIStackView(arrangedSubviews: [caption("Yazı opaklığı"), opacityValue])
        top.axis = .horizontal
        return vstack([top, opacitySlider], spacing: 6)
    }

    private func weightBlock() -> UIView {
        weightControl.tintColor = Theme.accent
        return vstack([caption("Kalınlık"), weightControl], spacing: 8)
    }

    private func sizeBlock() -> UIView {
        sizeSlider.minimumValue = 0.6
        sizeSlider.maximumValue = 1.8
        sizeSlider.tintColor = Theme.accent
        let small = UILabel()
        small.text = "A"
        small.textColor = .white
        small.font = UIFont.systemFont(ofSize: 14)
        let big = UILabel()
        big.text = "A"
        big.textColor = .white
        big.font = UIFont.systemFont(ofSize: 28)
        let row = UIStackView(arrangedSubviews: [small, sizeSlider, big])
        row.axis = .horizontal
        row.spacing = 12
        row.alignment = .center
        return vstack([caption("Boyut"), row], spacing: 8)
    }

    private func resetBlock() -> UIView {
        let b = UIButton(type: .system)
        b.setTitle("Kelime konumunu ortala", for: .normal)
        b.tintColor = Theme.accent
        b.heightAnchor.constraint(equalToConstant: 36).isActive = true
        b.addTarget(self, action: #selector(resetPosition), for: .touchUpInside)
        return b
    }

    private func makeCell(_ content: UIView) -> UITableViewCell {
        let c = UITableViewCell(style: .default, reuseIdentifier: nil)
        c.backgroundColor = UIColor(white: 0.11, alpha: 1)
        c.selectionStyle = .none
        content.translatesAutoresizingMaskIntoConstraints = false
        c.contentView.addSubview(content)
        let bottom = content.bottomAnchor.constraint(equalTo: c.contentView.bottomAnchor, constant: -12)
        bottom.priority = UILayoutPriority(999)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: c.contentView.topAnchor, constant: 12),
            bottom,
            content.leadingAnchor.constraint(equalTo: c.contentView.leadingAnchor, constant: 16),
            content.trailingAnchor.constraint(equalTo: c.contentView.trailingAnchor, constant: -16)
        ])
        return c
    }

    // MARK: - Bağlantılar

    private func wireControls() {
        themeGrid.onSelect = { [weak self] i in self?.themeSelected(i) }
        highlightGrid.onSelect = { [weak self] i in
            Store.highlightIndex = (i >= ReadingTheme.highlightColors.count) ? -1 : i
            self?.colorsChanged(structure: false)
        }
        targetControl.addTarget(self, action: #selector(targetChanged), for: .valueChanged)
        for s in [hueSlider, satSlider, briSlider] {
            s.addTarget(self, action: #selector(hsbChanged), for: .valueChanged)
        }
        opacitySlider.addTarget(self, action: #selector(opacityChanged), for: .valueChanged)
        weightControl.addTarget(self, action: #selector(weightChanged), for: .valueChanged)
        sizeSlider.addTarget(self, action: #selector(sizeChanged), for: .valueChanged)
    }

    /// Kayıtlı ayarları kontrollere yansıt
    private func syncFromStore() {
        previewBox.backgroundColor = ReadingTheme.background
        themeGrid.selectedIndex = ReadingTheme.themeIndex
        let hi = Store.highlightIndex
        highlightGrid.selectedIndex = (hi >= 0 && hi < ReadingTheme.highlightColors.count)
            ? hi : ReadingTheme.highlightColors.count
        opacitySlider.value = Float(ReadingTheme.opacity)
        opacityValue.text = "%\(Int((ReadingTheme.opacity * 100).rounded()))"
        weightControl.selectedSegmentIndex = max(0, min(Store.weightIndex, Appearance.weights.count - 1))
        sizeSlider.value = Float(Store.sizeScale)
        loadSliders()
    }

    private func loadSliders() {
        let hexStr = targetControl.selectedSegmentIndex == 0 ? Store.customBg : Store.customFg
        let c = UIColor(hex: hexStr)
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        hsb = (h, s, b)
        hueSlider.value = h
        satSlider.value = s
        briSlider.value = b
        updateSliderLooks()
    }

    private func updateSliderLooks() {
        let h = hsb.h, s = hsb.s, b = hsb.b
        hueSlider.colors = (0...6).map { UIColor(hue: CGFloat($0) / 6, saturation: 1, brightness: 1, alpha: 1) }
        satSlider.colors = [UIColor(hue: h, saturation: 0, brightness: b, alpha: 1),
                            UIColor(hue: h, saturation: 1, brightness: b, alpha: 1)]
        briSlider.colors = [UIColor(hue: h, saturation: s, brightness: 0, alpha: 1),
                            UIColor(hue: h, saturation: s, brightness: 1, alpha: 1)]
        let current = UIColor(hue: h, saturation: s, brightness: b, alpha: 1)
        hueSlider.thumbColor = UIColor(hue: h, saturation: 1, brightness: 1, alpha: 1)
        satSlider.thumbColor = current
        briSlider.thumbColor = current
        hexLabel.text = "#" + current.hex
    }

    private func colorsChanged(structure: Bool) {
        previewBox.backgroundColor = ReadingTheme.background
        preview.refresh()
        if structure { table.reloadData() }
        onChange?()
    }

    // MARK: - Eylemler

    @objc private func done() { dismiss(animated: true) }

    @objc private func nextSample() {
        sampleIndex = (sampleIndex + 1) % sample.count
        preview.show(sample[sampleIndex])
    }

    private func themeSelected(_ i: Int) {
        let wasCustom = ReadingTheme.isCustom
        if i == ReadingTheme.customIndex && !wasCustom {
            // Özel renklere şu anki temanın renkleriyle başla
            Store.customBg = ReadingTheme.background.hex
            Store.customFg = ReadingTheme.baseText.hex
        }
        Store.themeIndex = i
        if ReadingTheme.isCustom && !wasCustom { loadSliders() }
        colorsChanged(structure: wasCustom != ReadingTheme.isCustom)
    }

    @objc private func targetChanged() {
        loadSliders()
    }

    @objc private func hsbChanged() {
        hsb = (hueSlider.value, satSlider.value, briSlider.value)
        let c = UIColor(hue: hsb.h, saturation: hsb.s, brightness: hsb.b, alpha: 1)
        if targetControl.selectedSegmentIndex == 0 {
            Store.customBg = c.hex
        } else {
            Store.customFg = c.hex
        }
        updateSliderLooks()
        colorsChanged(structure: false)
    }

    @objc private func opacityChanged() {
        Store.textOpacity = Double(opacitySlider.value)
        opacityValue.text = "%\(Int((opacitySlider.value * 100).rounded()))"
        colorsChanged(structure: false)
    }

    @objc private func weightChanged() {
        Store.weightIndex = weightControl.selectedSegmentIndex
        preview.refresh()
        table.reloadData()
        onChange?()
    }

    @objc private func sizeChanged() {
        Store.sizeScale = Double(sizeSlider.value)
        preview.refresh()
        onChange?()
    }

    @objc private func resetPosition() {
        Store.offset = 0
        Store.offsetY = 0
        onChange?()
    }

    // MARK: - Tablo

    func numberOfSections(in tableView: UITableView) -> Int { return 4 }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0: return ReadingTheme.isCustom ? 3 : 2
        case 1: return 1
        case 2: return 3
        default: return families.count
        }
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch section {
        case 0: return "TEMA (ARKA PLAN VE YAZI RENGİ)"
        case 1: return "VURGULANAN HARFİN RENGİ"
        case 2: return "YAZI"
        default: return "YAZI TİPİ"
        }
    }

    func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        if section == 0 {
            return "Hazır temalarda yazı rengi otomatik seçilir. Son daireyi (renkli) seçersen arka planı ve yazı rengini ayrı ayrı sen belirlersin."
        }
        if section == 1 {
            return "Son seçenek (çizgili daire) hiç renk vermez; harf diğerleriyle aynı renkte kalır."
        }
        return nil
    }

    func tableView(_ tableView: UITableView, willDisplayHeaderView view: UIView, forSection section: Int) {
        (view as? UITableViewHeaderFooterView)?.textLabel?.textColor = UIColor(white: 0.6, alpha: 1)
    }

    func tableView(_ tableView: UITableView, willDisplayFooterView view: UIView, forSection section: Int) {
        (view as? UITableViewHeaderFooterView)?.textLabel?.textColor = UIColor(white: 0.45, alpha: 1)
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        switch indexPath.section {
        case 0:
            if indexPath.row == 0 { return themeCell }
            if ReadingTheme.isCustom { return indexPath.row == 1 ? customCell : opacityCell }
            return opacityCell
        case 1:
            return highlightCell
        case 2:
            return [weightCell, sizeCell, resetCell][indexPath.row]
        default:
            let cell = tableView.dequeueReusableCell(withIdentifier: "font")
                ?? UITableViewCell(style: .default, reuseIdentifier: "font")
            let fam = families[indexPath.row]
            cell.backgroundColor = UIColor(white: 0.11, alpha: 1)
            cell.tintColor = Theme.accent
            cell.textLabel?.textColor = .white
            cell.textLabel?.text = fam == "Sistem" ? "Sistem (San Francisco)" : fam
            cell.textLabel?.font = Appearance.font(family: fam, size: 21)
            cell.accessoryType = (fam == Store.fontFamily) ? .checkmark : .none
            let sel = UIView()
            sel.backgroundColor = UIColor(white: 0.18, alpha: 1)
            cell.selectedBackgroundView = sel
            return cell
        }
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard indexPath.section == 3 else { return }
        Store.fontFamily = families[indexPath.row]
        preview.refresh()
        table.reloadData()
        onChange?()
    }
}
