import UIKit

final class LibraryViewController: UIViewController, UITableViewDataSource, UITableViewDelegate, UIDocumentPickerDelegate {
    private let table = UITableView(frame: .zero, style: .plain)
    private let bottomBar = UIToolbar()   // bu ekranın KENDİ alt çubuğu (ortak çubuk değil)
    private let spinner = UIActivityIndicatorView(style: .whiteLarge)
    private let emptyLabel = UILabel()
    private var items: [Book] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Kütüphane"
        view.backgroundColor = .black
        navigationItem.backBarButtonItem = UIBarButtonItem(title: "Geri", style: .plain, target: nil, action: nil)
        navigationItem.leftBarButtonItem =
            UIBarButtonItem(title: "Aa", style: .plain, target: self, action: #selector(openSettings))
        let barItems = [
            UIBarButtonItem(title: "Dosya", style: .plain, target: self, action: #selector(addFile)),
            UIBarButtonItem(title: "Metin", style: .plain, target: self, action: #selector(addText)),
            UIBarButtonItem(title: "Web", style: .plain, target: self, action: #selector(addWeb))
        ]
        for it in barItems {
            it.setTitleTextAttributes([.font: UIFont.systemFont(ofSize: 18, weight: .semibold)], for: .normal)
        }
        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        Theme.styleToolbar(bottomBar)
        view.addSubview(bottomBar)
        bottomBar.items = [
            barItems[0],
            UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
            barItems[1],
            UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil),
            barItems[2]
        ]

        table.translatesAutoresizingMaskIntoConstraints = false
        table.backgroundColor = .black
        table.separatorColor = UIColor(white: 0.2, alpha: 1)
        table.dataSource = self
        table.delegate = self
        table.tableFooterView = UIView()
        view.addSubview(table)

        emptyLabel.translatesAutoresizingMaskIntoConstraints = false
        emptyLabel.text = "Kütüphane boş.\nAşağıdan “Dosya” ile PDF, EPUB, DOCX, DOC, TXT ekle,\n“Metin” ile yapıştır ya da “Web” ile internetten oku."
        emptyLabel.textColor = UIColor(white: 0.5, alpha: 1)
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.font = UIFont.systemFont(ofSize: 16)
        view.addSubview(emptyLabel)

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        view.addSubview(spinner)

        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            table.topAnchor.constraint(equalTo: g.topAnchor),
            table.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),
            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: g.bottomAnchor),
            table.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            table.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            emptyLabel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            emptyLabel.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            emptyLabel.leadingAnchor.constraint(greaterThanOrEqualTo: g.leadingAnchor, constant: 24),
            emptyLabel.trailingAnchor.constraint(lessThanOrEqualTo: g.trailingAnchor, constant: -24),
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    private func reload() {
        items = Library.shared.books.sorted { $0.opened > $1.opened }
        table.reloadData()
        emptyLabel.isHidden = !items.isEmpty
    }

    // MARK: - Butonlar

    @objc private func openSettings() {
        let nav = UINavigationController(rootViewController: SettingsViewController())
        Theme.style(nav)
        present(nav, animated: true)
    }

    @objc private func addText() {
        navigationController?.pushViewController(InputViewController(), animated: true)
    }

    @objc private func addWeb() {
        navigationController?.pushViewController(BrowserViewController(), animated: true)
    }

    @objc private func addFile() {
        let picker = UIDocumentPickerViewController(documentTypes: ["public.data"], in: .import)
        picker.allowsMultipleSelection = true
        picker.delegate = self
        present(picker, animated: true)
    }

    // MARK: - Dosya içe aktarma

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard !urls.isEmpty else { return }
        spinner.startAnimating()
        view.isUserInteractionEnabled = false

        DispatchQueue.global(qos: .userInitiated).async {
            var added: [(title: String, text: String, count: Int)] = []
            var errors: [String] = []
            for url in urls {
                let name = url.deletingPathExtension().lastPathComponent
                let access = url.startAccessingSecurityScopedResource()
                do {
                    let t = try TextExtractor.extract(from: url)
                    added.append((title: name, text: t, count: Library.tokenize(t).count))
                } catch {
                    errors.append("\(name): \(error.localizedDescription)")
                }
                if access { url.stopAccessingSecurityScopedResource() }
            }

            DispatchQueue.main.async {
                var lastBook: Book?
                for a in added {
                    lastBook = Library.shared.add(title: a.title, text: a.text, wordCount: a.count)
                }
                self.spinner.stopAnimating()
                self.view.isUserInteractionEnabled = true
                self.reload()

                if !errors.isEmpty {
                    let a = UIAlertController(title: "İçe aktarılamadı", message: errors.joined(separator: "\n\n"),
                                              preferredStyle: .alert)
                    a.addAction(UIAlertAction(title: "Tamam", style: .default))
                    self.present(a, animated: true)
                } else if added.count == 1, let b = lastBook {
                    self.open(b)
                }
            }
        }
    }

    // MARK: - Kitap açma

    private func open(_ book: Book) {
        spinner.startAnimating()
        view.isUserInteractionEnabled = false
        DispatchQueue.global(qos: .userInitiated).async {
            let words = Library.shared.words(for: book)
            DispatchQueue.main.async {
                self.spinner.stopAnimating()
                self.view.isUserInteractionEnabled = true
                if words.isEmpty {
                    let a = UIAlertController(title: "Metin bulunamadı", message: nil, preferredStyle: .alert)
                    a.addAction(UIAlertAction(title: "Tamam", style: .default))
                    self.present(a, animated: true)
                } else {
                    self.navigationController?.pushViewController(BookViewController(book: book, words: words),
                                                                  animated: true)
                }
            }
        }
    }

    // MARK: - Tablo

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return items.count
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "book")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "book")
        let b = items[indexPath.row]
        cell.backgroundColor = .black
        cell.accessoryType = .disclosureIndicator
        let sel = UIView()
        sel.backgroundColor = UIColor(white: 0.15, alpha: 1)
        cell.selectedBackgroundView = sel
        cell.textLabel?.text = b.title
        cell.textLabel?.textColor = .white
        cell.textLabel?.font = UIFont.systemFont(ofSize: 18, weight: .semibold)

        let pct = Int((b.progress * 100).rounded())
        let remainMin = max(b.wordCount - b.lastIndex, 0) / max(Store.wpm, 1)
        let remain = remainMin >= 60 ? "\(remainMin / 60) sa \(remainMin % 60) dk" : "\(remainMin) dk"
        var detail = "\(b.wordCount) kelime  •  %\(pct) okundu  •  kalan ≈ \(remain)"
        if let u = b.url, let host = URL(string: u)?.host {
            detail = host.replacingOccurrences(of: "www.", with: "") + "  •  " + detail
        }
        cell.detailTextLabel?.text = detail
        cell.detailTextLabel?.textColor = UIColor(white: 0.55, alpha: 1)
        cell.detailTextLabel?.font = UIFont.systemFont(ofSize: 13)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        open(items[indexPath.row])
    }

    func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle,
                   forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        let b = items[indexPath.row]
        Library.shared.delete(id: b.id)
        items.remove(at: indexPath.row)
        tableView.deleteRows(at: [indexPath], with: .automatic)
        emptyLabel.isHidden = !items.isEmpty
    }
}
