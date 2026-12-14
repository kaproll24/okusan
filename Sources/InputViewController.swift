import UIKit

final class InputViewController: UIViewController {
    private let textView = UITextView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Hızlı Oku"
        view.backgroundColor = .black
        navigationItem.backBarButtonItem = UIBarButtonItem(title: "Metin", style: .plain, target: nil, action: nil)

        navigationItem.leftBarButtonItems = [
            UIBarButtonItem(title: "Yapıştır", style: .plain, target: self, action: #selector(pasteTapped)),
            UIBarButtonItem(title: "Temizle", style: .plain, target: self, action: #selector(clearTapped))
        ]
        navigationItem.rightBarButtonItem =
            UIBarButtonItem(title: "Oku", style: .done, target: self, action: #selector(readTapped))

        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.backgroundColor = UIColor(white: 0.1, alpha: 1)
        textView.textColor = .white
        textView.font = UIFont.systemFont(ofSize: 18)
        textView.keyboardAppearance = .dark
        textView.keyboardDismissMode = .interactive
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 10, bottom: 12, right: 10)
        textView.text = Store.text
        view.addSubview(textView)

        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: g.topAnchor, constant: 12),
            textView.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 12),
            textView.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -12),
            textView.bottomAnchor.constraint(equalTo: g.bottomAnchor, constant: -12)
        ])

        NotificationCenter.default.addObserver(self, selector: #selector(keyboardChanged(_:)),
                                               name: UIResponder.keyboardWillChangeFrameNotification, object: nil)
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

    @objc private func readTapped() {
        view.endEditing(true)
        let text = textView.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if text != Store.text {
            Store.text = text
            Store.index = 0
        }
        navigationController?.pushViewController(ReaderViewController(text: text), animated: true)
    }
}
