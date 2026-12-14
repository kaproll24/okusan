import UIKit

/// Yazı tipi, kalınlık ve boyut ayarları (canlı önizlemeli)
final class SettingsViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    var onChange: (() -> Void)?

    private let preview = WordView()
    private let sample = ["okuyucu", "hızlıca", "Kitaplık", "dikkat", "İstanbul", "çalışkanlık"]
    private var sampleIndex = 0
    private let weightControl = UISegmentedControl(items: Appearance.weights.map { $0.name })
    private let sizeSlider = UISlider()
    private let table = UITableView(frame: .zero, style: .plain)
    private let families = Appearance.families

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Görünüm"
        view.backgroundColor = .black
        navigationItem.rightBarButtonItem =
            UIBarButtonItem(title: "Bitti", style: .done, target: self, action: #selector(done))

        preview.translatesAutoresizingMaskIntoConstraints = false
        preview.show(sample[0])
        preview.addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(nextSample)))
        view.addSubview(preview)

        weightControl.selectedSegmentIndex = max(0, min(Store.weightIndex, Appearance.weights.count - 1))
        weightControl.tintColor = Theme.accent
        weightControl.addTarget(self, action: #selector(weightChanged), for: .valueChanged)

        sizeSlider.minimumValue = 0.6
        sizeSlider.maximumValue = 1.8
        sizeSlider.value = Float(Store.sizeScale)
        sizeSlider.tintColor = Theme.accent
        sizeSlider.addTarget(self, action: #selector(sizeChanged), for: .valueChanged)

        let small = UILabel()
        small.text = "A"
        small.textColor = .white
        small.font = UIFont.systemFont(ofSize: 14)
        let big = UILabel()
        big.text = "A"
        big.textColor = .white
        big.font = UIFont.systemFont(ofSize: 28)
        let sizeRow = UIStackView(arrangedSubviews: [small, sizeSlider, big])
        sizeRow.axis = .horizontal
        sizeRow.spacing = 12
        sizeRow.alignment = .center

        let resetBtn = UIButton(type: .system)
        resetBtn.setTitle("Kelime konumunu ortala", for: .normal)
        resetBtn.tintColor = Theme.accent
        resetBtn.addTarget(self, action: #selector(resetPosition), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [weightControl, sizeRow, resetBtn])
        stack.axis = .vertical
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        table.translatesAutoresizingMaskIntoConstraints = false
        table.backgroundColor = .black
        table.separatorColor = UIColor(white: 0.2, alpha: 1)
        table.dataSource = self
        table.delegate = self
        table.tableFooterView = UIView()
        view.addSubview(table)

        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            preview.topAnchor.constraint(equalTo: g.topAnchor, constant: 8),
            preview.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            preview.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            preview.heightAnchor.constraint(equalToConstant: 170),
            stack.topAnchor.constraint(equalTo: preview.bottomAnchor, constant: 8),
            stack.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -16),
            table.topAnchor.constraint(equalTo: stack.bottomAnchor, constant: 8),
            table.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    private func changed(reloadTable: Bool) {
        preview.refresh()
        if reloadTable { table.reloadData() }
        onChange?()
    }

    @objc private func done() { dismiss(animated: true) }

    @objc private func nextSample() {
        sampleIndex = (sampleIndex + 1) % sample.count
        preview.show(sample[sampleIndex])
    }

    @objc private func weightChanged() {
        Store.weightIndex = weightControl.selectedSegmentIndex
        changed(reloadTable: true)
    }

    @objc private func sizeChanged() {
        Store.sizeScale = Double(sizeSlider.value)
        changed(reloadTable: false)
    }

    @objc private func resetPosition() {
        Store.offset = 0
        Store.offsetY = 0
        onChange?()
    }

    // MARK: - Yazı tipi listesi

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return families.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "font")
            ?? UITableViewCell(style: .default, reuseIdentifier: "font")
        let fam = families[indexPath.row]
        cell.backgroundColor = .black
        cell.tintColor = Theme.accent
        cell.textLabel?.textColor = .white
        cell.textLabel?.text = fam == "Sistem" ? "Sistem (San Francisco)" : fam
        cell.textLabel?.font = Appearance.font(family: fam, size: 21)
        cell.accessoryType = (fam == Store.fontFamily) ? .checkmark : .none
        let sel = UIView()
        sel.backgroundColor = UIColor(white: 0.15, alpha: 1)
        cell.selectedBackgroundView = sel
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        Store.fontFamily = families[indexPath.row]
        changed(reloadTable: true)
    }
}
