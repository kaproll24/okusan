import UIKit

/// Metin yapıştırıp kütüphaneye ekleme ekranı
final class InputViewController: UIViewController {
    private let textView = UITextView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Metin Ekle"
        view.backgroundColor = .black
        navigationItem.rightBarButtonItem =
            UIBarButtonItem(title: "Ekle", style: .done, target: self, action: #selector(addTapped))

        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.backgroundColor = UIColor(white: 0.1, alpha: 1)
        textView.textColor = .white
        textView.font = UIFont.systemFont(ofSize: 18)
        textView.keyboardAppearance = .dark
        textView.keyboardDismissMode = .interactive
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 10, bottom: 12, right: 10)
        view.addSubview(textView)

        let pasteBtn = makeButton("Panodan Yapıştır", #selector(pasteTapped))
        let clearBtn = makeButton("Temizle", #selector(clearTapped))
        let row = UIStackView(arrangedSubviews: [pasteBtn, clearBtn])
        row.axis = .horizontal
        row.distribution = .fillEqually
        row.spacing = 10
        row.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(row)

        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 12),
            row.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -12),
            row.bottomAnchor.constraint(equalTo: g.bottomAnchor, constant: -12),
            textView.topAnchor.constraint(equalTo: g.topAnchor, constant: 12),
            textView.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 12),
            textView.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -12),
            textView.bottomAnchor.constraint(equalTo: row.topAnchor, constant: -12)
        ])

        NotificationCenter.default.addObserver(self, selector: #selector(keyboardChanged(_:)),
                                               name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
    }

    private func makeButton(_ title: String, _ action: Selector) -> UIButton {
        let b = UIButton(type: .system)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = UIFont.systemFont(ofSize: 17, weight: .medium)
        b.tintColor = Theme.accent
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

    @objc private func pasteTapped() {
        if let s = UIPasteboard.general.string { textView.text = s }
    }

    @objc private func clearTapped() {
        textView.text = ""
    }

    @objc private func addTapped() {
        view.endEditing(true)
        let text = (textView.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        let firstLine = text.components(separatedBy: .newlines)
            .first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) ?? "Metin"
        var title = String(firstLine.trimmingCharacters(in: .whitespaces).prefix(40))
        if title.isEmpty { title = "Metin" }

        let words = Library.tokenize(text)
        let book = Library.shared.add(title: title, text: text, wordCount: words.count)

        // Bu ekranı kitap gezinme ekranıyla değiştir
        if let nav = navigationController {
            var vcs = nav.viewControllers
            vcs.removeLast()
            vcs.append(BookViewController(book: book, words: words))
            nav.setViewControllers(vcs, animated: true)
        }
    }
}
