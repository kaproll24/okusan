import UIKit

/// Yer imleri / Favoriler / Okuma listesi / Geçmiş ekranı
final class WebListViewController: UIViewController, UITableViewDataSource, UITableViewDelegate {
    /// (adres, hemen hızlı oku)
    var onOpen: ((String, Bool) -> Void)?

    private let seg = UISegmentedControl(items: ["Yer İmleri", "Favoriler", "Okuma", "Geçmiş"])
    private let kinds: [WebKind] = [.bookmark, .favorite, .reading, .history]
    private let table = UITableView(frame: .zero, style: .plain)
    private let emptyLabel = UILabel()
    private var items: [WebItem] = []
    private var kind: WebKind { return kinds[max(0, min(seg.selectedSegmentIndex, kinds.count - 1))] }

    private let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "tr_TR")
        f.dateStyle = .short
        f.timeStyle = .short
        return f
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Web Listeleri"
        view.backgroundColor = .black
        navigationItem.rightBarButtonItem =
            UIBarButtonItem(title: "Bitti", style: .done, target: self, action: #selector(done))

        seg.selectedSegmentIndex = 0
        seg.tintColor = Theme.accent
        seg.translatesAutoresizingMaskIntoConstraints = false
        seg.addTarget(self, action: #selector(segChanged), for: .valueChanged)
        view.addSubview(seg)

        table.translatesAutoresizingMaskIntoConstraints = false
        table.backgroundColor = .black
        table.separatorColor = UIColor(white: 0.2, alpha: 1)
        table.dataSource = self
        table.delegate = self
        table.tableFooterView = UIView()
        view.addSubview(table)

        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.textColor = UIColor(white: 0.5, alpha: 1)
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.font = UIFont.systemFont(ofSize: 16)
        view.addSubview(emptyLabel)

        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            seg.topAnchor.constraint(equalTo: g.topAnchor, constant: 10),
            seg.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 12),
            seg.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -12),
            table.topAnchor.constraint(equalTo: seg.bottomAnchor, constant: 10),
            table.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            table.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(greaterThanOrEqualTo: g.leadingAnchor, constant: 24),
            emptyLabel.trailingAnchor.constraint(lessThanOrEqualTo: g.trailingAnchor, constant: -24)
        ])
        reload()
    }

    private func reload() {
        items = WebStore.shared.items(kind)
        table.reloadData()
        emptyLabel.isHidden = !items.isEmpty
        switch kind {
        case .bookmark: emptyLabel.text = "Yer imi yok.\nTarayıcıda ★ düğmesinden ekleyebilirsin."
        case .favorite: emptyLabel.text = "Favori yok.\nFavoriler tarayıcının başlangıç sayfasında görünür."
        case .reading: emptyLabel.text = "Okuma listesi boş.\nSayfayı ★ menüsünden okuma listesine ekle,\nsonra buradan sola kaydırıp “Hızlı Oku”ya bas."
        case .history: emptyLabel.text = "Geçmiş boş."
        }
        navigationItem.leftBarButtonItem = (kind == .history && !items.isEmpty)
            ? UIBarButtonItem(title: "Temizle", style: .plain, target: self, action: #selector(clearHistory))
            : nil
    }

    @objc private func segChanged() { reload() }
    @objc private func done() { dismiss(animated: true) }

    @objc private func clearHistory() {
        let a = UIAlertController(title: "Geçmiş silinsin mi?", message: nil, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Vazgeç", style: .cancel))
        a.addAction(UIAlertAction(title: "Sil", style: .destructive) { [weak self] _ in
            WebStore.shared.clearHistory()
            self?.reload()
        })
        present(a, animated: true)
    }

    private func open(_ item: WebItem, autoRead: Bool) {
        dismiss(animated: true) { [weak self] in
            self?.onOpen?(item.url, autoRead)
        }
    }

    // MARK: - Tablo

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "item")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "item")
        let it = items[indexPath.row]
        cell.backgroundColor = .black
        let sel = UIView()
        sel.backgroundColor = UIColor(white: 0.15, alpha: 1)
        cell.selectedBackgroundView = sel

        cell.textLabel?.text = it.title
        cell.textLabel?.font = UIFont.systemFont(ofSize: 17, weight: .medium)
        cell.textLabel?.textColor = (kind == .reading && it.isRead) ? UIColor(white: 0.45, alpha: 1) : .white

        let host = (URL(string: it.url)?.host ?? it.url).replacingOccurrences(of: "www.", with: "")
        var sub = host
        if kind == .reading { sub += it.isRead ? "  •  okundu" : "  •  okunmadı" }
        if kind == .history { sub += "  •  " + dateFormatter.string(from: it.date) }
        cell.detailTextLabel?.text = sub
        cell.detailTextLabel?.textColor = UIColor(white: 0.55, alpha: 1)
        cell.detailTextLabel?.font = UIFont.systemFont(ofSize: 13)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        open(items[indexPath.row], autoRead: false)
    }

    func tableView(_ tableView: UITableView, editActionsForRowAt indexPath: IndexPath) -> [UITableViewRowAction]? {
        let item = items[indexPath.row]
        let del = UITableViewRowAction(style: .destructive, title: "Sil") { [weak self] _, _ in
            guard let self = self else { return }
            WebStore.shared.remove(self.kind, id: item.id)
            self.reload()
        }
        guard kind == .reading else { return [del] }

        let fast = UITableViewRowAction(style: .normal, title: "Hızlı Oku") { [weak self] _, _ in
            self?.open(item, autoRead: true)
        }
        fast.backgroundColor = Theme.accent
        let toggle = UITableViewRowAction(style: .normal, title: item.isRead ? "Okunmadı" : "Okundu") { [weak self] _, _ in
            WebStore.shared.setRead(id: item.id, read: !item.isRead)
            self?.reload()
        }
        toggle.backgroundColor = UIColor(white: 0.35, alpha: 1)
        return [del, fast, toggle]
    }
}
