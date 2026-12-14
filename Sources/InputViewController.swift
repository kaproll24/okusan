import UIKit

final class InputViewController: UIViewController, UIDocumentPickerDelegate {
    private let textView = UITextView()
    private let spinner = UIActivityIndicatorView(style: .whiteLarge)
    private var fullText: String?      // büyük (dosyadan gelen) metin
    private var pendingTitle = ""
    private let largeLimit = 20000
    private let accent = UIColor(red: 1, green: 0.27, blue: 0.27, alpha: 1)

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Hızlı Oku"
        view.backgroundColor = .black
        navigationItem.backBarButtonItem = UIBarButtonItem(title: "Metin", style: .plain, target: nil, action: nil)
        navigationItem.rightBarButtonItem =
            UIBarButtonItem(title: "Oku", style: .done, target: self, action: #selector(readTapped))

        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.backgroundColor = UIColor(white: 0.1, alpha: 1)
        textView.textColor = .white
        textView.font = UIFont.systemFont(ofSize: 18)
        textView.keyboardAppearance = .dark
        textView.keyboardDismissMode = .interactive
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 10, bottom: 12, right: 10)
        view.addSubview(textView)

        let fileBtn = makeButton("Dosya Aç", #selector(openFile))
        let pasteBtn = makeButton("Yapıştır", #selector(pasteTapped))
        let clearBtn = makeButton("Temizle", #selector(clearTapped))
        let row = UIStackView(arrangedSubviews: [fileBtn, pasteBtn, clearBtn])
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(row)

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        view.addSubview(spinner)

        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 12),
            row.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -12),
            row.bottomAnchor.constraint(equalTo: g.bottomAnchor, constant: -12),
            textView.topAnchor.constraint(equalTo: g.topAnchor, constant: 12),
            textView.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 12),
            textView.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -12),
            textView.bottomAnchor.constraint(equalTo: row.topAnchor, constant: -12),
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])

        let saved = Store.text
        if saved.utf8.count > largeLimit {
            showLarge(saved, title: Store.title)
        } else {
            textView.text = saved
        }

        NotificationCenter.default.addObserver(self, selector: #selector(keyboardChanged(_:)),
                                               name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
    }

    private func makeButton(_ title: String, _ action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = UIFont.systemFont(ofSize: 17, weight: .medium)
        b.tintColor = accent
        b.backgroundColor = UIColor(white: 0.14, alpha: 1)
        b.layer.cornerRadius = 10
        b.heightAnchor.constraint(equalToConstant: 46).isActive = true
        b.addTarget(self, action: action, for: .touchUpInside)
        return b
    }

    @objc private func keyboardChanged(_ n: Notification) {
        guard let frame = (n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue)?.cgRectValue else { return }
        let local = view.convert(frame, from: nil)
        let overlap = max(0, view.bounds.maxY - local.minY)
        textView.contentInset.bottom = overlap
        textView.scrollIndicatorInsets.bottom = overlap
    }

    // MARK: - Metin durumu

    private func showLarge(_ text: String, title: String) {
        fullText = text
        let words = text.split(whereSeparator: { $0.isWhitespace }).count
        let head = title.isEmpty ? "Yüklü metin" : title
        textView.isEditable = false
        textView.text = "📄 \(head)\n\(words) kelime\n\n" + String(text.prefix(1500)) + " …"
        textView.contentOffset = .zero
    }

    private func setEditable(_ text: String) {
        fullText = nil
        pendingTitle = ""
        textView.isEditable = true
        textView.text = text
    }

    @objc private func pasteTapped() {
        if let s = UIPasteboard.general.string { setEditable(s) }
    }

    @objc private func clearTapped() {
        setEditable("")
    }

    @objc private func readTapped() {
        view.endEditing(true)
        let raw = fullText ?? textView.text ?? ""
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if text != Store.text {
            Store.text = text
            Store.index = 0
            Store.title = pendingTitle
        }
        navigationController?.pushViewController(ReaderViewController(text: text), animated: true)
    }

    // MARK: - Dosya içe aktarma

    @objc private func openFile() {
        view.endEditing(true)
        let picker = UIDocumentPickerViewController(documentTypes: ["public.data"], in: .import)
        picker.delegate = self
        present(picker, animated: true)
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        guard let url = urls.first else { return }
        let name = url.deletingPathExtension().lastPathComponent
        spinner.startAnimating()
        view.isUserInteractionEnabled = false

        DispatchQueue.global(qos: .userInitiated).async {
            let access = url.startAccessingSecurityScopedResource()
            var text: String?
            var failure: Error?
            do {
                text = try TextExtractor.extract(from: url)
            } catch {
                failure = error
            }
            if access { url.stopAccessingSecurityScopedResource() }

            DispatchQueue.main.async {
                self.spinner.stopAnimating()
                self.view.isUserInteractionEnabled = true
                if let t = text {
                    self.pendingTitle = name
                    if t.utf8.count > self.largeLimit {
                        self.showLarge(t, title: name)
                    } else {
                        self.fullText = nil
                        self.textView.isEditable = true
                        self.textView.text = t
                    }
                } else {
                    let msg = failure?.localizedDescription ?? "Dosya okunamadı."
                    let a = UIAlertController(title: "İçe aktarılamadı", message: msg, preferredStyle: .alert)
                    a.addAction(UIAlertAction(title: "Tamam", style: .default))
                    self.present(a, animated: true)
                }
            }
        }
    }
}
