import UIKit
import WebKit
import Security

/// Uygulama içi tarayıcı: gezinme, yer imi/favori/okuma listesi ve sayfadan hızlı okuma
final class BrowserViewController: UIViewController, WKNavigationDelegate, WKUIDelegate,
                                   UITextFieldDelegate, UITableViewDataSource, UITableViewDelegate {

    private struct StartSection {
        let title: String
        let kind: WebKind
        let items: [WebItem]
    }

    private let webView: WKWebView
    private let bottomBar = UIToolbar()   // bu ekranın KENDİ alt çubuğu (ortak çubuk değil)
    private let progressBar = UIProgressView(progressViewStyle: .bar)
    private let addressField = UITextField()
    private var addressWidth: NSLayoutConstraint!
    private let startTable = UITableView(frame: .zero, style: .grouped)
    private let emptyLabel = UILabel()
    private let spinner = UIActivityIndicatorView(style: .whiteLarge)
    private var observers: [NSKeyValueObservation] = []

    private var startSections: [StartSection] = []
    private var pendingAutoRead = false
    private var currentIsPDF = false
    private var desktopMode = false
    private let initialURL: String?

    // Sertifikası cihazda doğrulanamayan sitelere kullanıcı onayıyla bağlanma
    private struct TrustRequest {
        let host: String
        let trust: SecTrust
        let handler: (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    }
    private var trustedHosts: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "trustedHosts") ?? [])
    private var trustQueue: [TrustRequest] = []
    private var trustAlertShowing = false

    private var backItem: UIBarButtonItem!
    private var forwardItem: UIBarButtonItem!
    private var homeItem: UIBarButtonItem!
    private var reloadItem: UIBarButtonItem!
    private var starItem: UIBarButtonItem!
    private var listItem: UIBarButtonItem!
    private var readItem: UIBarButtonItem!

    private let desktopUA = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/15.6 Safari/605.1.15"

    private var isStart: Bool { return webView.isHidden }

    init(url: String? = nil) {
        initialURL = url
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        webView = WKWebView(frame: .zero, configuration: cfg)
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    // MARK: - Yaşam döngüsü

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        navigationItem.backBarButtonItem = UIBarButtonItem(title: "Geri", style: .plain, target: nil, action: nil)

        setupAddressField()
        readItem = UIBarButtonItem(title: "Oku", style: .done, target: self, action: #selector(readTapped))
        navigationItem.rightBarButtonItem = readItem

        webView.translatesAutoresizingMaskIntoConstraints = false
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = false
        view.addSubview(webView)

        progressBar.translatesAutoresizingMaskIntoConstraints = false
        progressBar.progressTintColor = Theme.accent
        progressBar.trackTintColor = .clear
        progressBar.alpha = 0
        view.addSubview(progressBar)

        startTable.translatesAutoresizingMaskIntoConstraints = false
        startTable.backgroundColor = .black
        startTable.separatorColor = UIColor(white: 0.2, alpha: 1)
        startTable.dataSource = self
        startTable.delegate = self
        startTable.keyboardDismissMode = .onDrag
        emptyLabel.text = "Adres çubuğuna bir adres ya da arama yaz.\n\nSık kullandığın siteleri ★ menüsünden favorilere ekle,\nburada görünsünler."
        emptyLabel.textColor = UIColor(white: 0.5, alpha: 1)
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        emptyLabel.font = UIFont.systemFont(ofSize: 16)
        startTable.backgroundView = emptyLabel
        view.addSubview(startTable)

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.hidesWhenStopped = true
        view.addSubview(spinner)

        bottomBar.translatesAutoresizingMaskIntoConstraints = false
        Theme.styleToolbar(bottomBar)
        view.addSubview(bottomBar)

        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            bottomBar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bottomBar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bottomBar.bottomAnchor.constraint(equalTo: g.bottomAnchor),
            webView.topAnchor.constraint(equalTo: g.topAnchor),
            webView.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),
            webView.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: g.trailingAnchor),
            startTable.topAnchor.constraint(equalTo: g.topAnchor),
            startTable.bottomAnchor.constraint(equalTo: bottomBar.topAnchor),
            startTable.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            startTable.trailingAnchor.constraint(equalTo: g.trailingAnchor),
            progressBar.topAnchor.constraint(equalTo: g.topAnchor),
            progressBar.leadingAnchor.constraint(equalTo: g.leadingAnchor),
            progressBar.trailingAnchor.constraint(equalTo: g.trailingAnchor),
            spinner.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])

        setupToolbar()
        observe()

        if let u = initialURL { load(u) } else { showStart() }
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reloadStart()
        updateToolbar()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        addressWidth.constant = max(160, view.bounds.width - 150)
    }

    // MARK: - Kurulum

    private func setupAddressField() {
        addressField.translatesAutoresizingMaskIntoConstraints = false
        addressField.backgroundColor = UIColor(white: 0.18, alpha: 1)
        addressField.textColor = .white
        addressField.tintColor = Theme.accent
        addressField.font = UIFont.systemFont(ofSize: 15)
        addressField.layer.cornerRadius = 10
        addressField.clipsToBounds = true
        addressField.keyboardType = .webSearch
        addressField.keyboardAppearance = .dark
        addressField.autocapitalizationType = .none
        addressField.autocorrectionType = .no
        addressField.returnKeyType = .go
        addressField.clearButtonMode = .whileEditing
        addressField.attributedPlaceholder = NSAttributedString(
            string: "Ara veya adres gir",
            attributes: [.foregroundColor: UIColor(white: 0.5, alpha: 1)])
        addressField.leftView = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        addressField.leftViewMode = .always
        addressField.delegate = self

        addressWidth = addressField.widthAnchor.constraint(equalToConstant: 250)
        NSLayoutConstraint.activate([
            addressWidth,
            addressField.heightAnchor.constraint(equalToConstant: 34)
        ])
        navigationItem.titleView = addressField
    }

    private func toolbarButton(_ title: String, size: CGFloat, action: Selector) -> UIBarButtonItem {
        let b = UIBarButtonItem(title: title, style: .plain, target: self, action: action)
        let attrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size, weight: .regular)]
        b.setTitleTextAttributes(attrs, for: .normal)
        b.setTitleTextAttributes(attrs, for: .disabled)
        return b
    }

    private func flex() -> UIBarButtonItem {
        return UIBarButtonItem(barButtonSystemItem: .flexibleSpace, target: nil, action: nil)
    }

    private func setupToolbar() {
        backItem = toolbarButton("‹", size: 34, action: #selector(backTapped))
        forwardItem = toolbarButton("›", size: 34, action: #selector(forwardTapped))
        homeItem = toolbarButton("⌂", size: 26, action: #selector(homeTapped))
        reloadItem = toolbarButton("↻", size: 26, action: #selector(reloadTapped))
        starItem = toolbarButton("☆", size: 26, action: #selector(pageMenuTapped))
        listItem = toolbarButton("☰", size: 24, action: #selector(listsTapped))
        bottomBar.items = [backItem, flex(), forwardItem, flex(), homeItem, flex(),
                        reloadItem, flex(), starItem, flex(), listItem]
    }

    private func observe() {
        observers.append(webView.observe(\.estimatedProgress, options: [.new]) { [weak self] _, _ in
            self?.updateProgress()
        })
        observers.append(webView.observe(\.isLoading, options: [.new]) { [weak self] _, _ in
            self?.updateProgress()
            self?.updateToolbar()
        })
        observers.append(webView.observe(\.canGoBack, options: [.new]) { [weak self] _, _ in
            self?.updateToolbar()
        })
        observers.append(webView.observe(\.canGoForward, options: [.new]) { [weak self] _, _ in
            self?.updateToolbar()
        })
        observers.append(webView.observe(\.url, options: [.new]) { [weak self] _, _ in
            self?.updateAddress()
            self?.updateToolbar()
        })
    }

    // MARK: - Durum güncelleme

    private func updateProgress() {
        progressBar.progress = Float(webView.estimatedProgress)
        progressBar.alpha = webView.isLoading ? 1 : 0
    }

    private func displayText(for url: URL?) -> String {
        guard let url = url else { return "" }
        return (url.host ?? url.absoluteString).replacingOccurrences(of: "www.", with: "")
    }

    private func updateAddress() {
        guard !addressField.isEditing else { return }
        addressField.text = isStart ? "" : displayText(for: webView.url)
    }

    private func updateToolbar() {
        let hasPage = !isStart
        backItem?.isEnabled = hasPage
        forwardItem?.isEnabled = (hasPage && webView.canGoForward) || (isStart && webView.url != nil)
        homeItem?.isEnabled = hasPage
        reloadItem?.isEnabled = hasPage
        reloadItem?.title = webView.isLoading ? "✕" : "↻"
        starItem?.isEnabled = hasPage
        readItem?.isEnabled = hasPage

        if hasPage, let u = webView.url?.absoluteString {
            let marked = WebStore.shared.contains(.bookmark, url: u) || WebStore.shared.contains(.favorite, url: u)
            starItem?.title = marked ? "★" : "☆"
        } else {
            starItem?.title = "☆"
        }
    }

    // MARK: - Başlangıç sayfası

    private func showStart() {
        webView.isHidden = true
        startTable.isHidden = false
        reloadStart()
        updateAddress()
        updateToolbar()
    }

    private func showWeb() {
        webView.isHidden = false
        startTable.isHidden = true
        updateAddress()
        updateToolbar()
    }

    private func reloadStart() {
        var s: [StartSection] = []
        let fav = WebStore.shared.items(.favorite)
        if !fav.isEmpty { s.append(StartSection(title: "Favoriler", kind: .favorite, items: fav)) }
        let unread = WebStore.shared.items(.reading).filter { !$0.isRead }
        if !unread.isEmpty {
            s.append(StartSection(title: "Okuma listesi", kind: .reading, items: Array(unread.prefix(8))))
        }
        let hist = WebStore.shared.items(.history)
        if !hist.isEmpty {
            s.append(StartSection(title: "Son ziyaretler", kind: .history, items: Array(hist.prefix(8))))
        }
        startSections = s
        emptyLabel.isHidden = !s.isEmpty
        startTable.reloadData()
    }

    // MARK: - Yükleme

    private func normalized(_ raw: String) -> URL? {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return nil }
        if t.contains("://"), let u = URL(string: t) { return u }
        let looksLikeHost = !t.contains(" ") && (t.contains(".") || t.hasPrefix("localhost"))
        if looksLikeHost, let u = URL(string: "https://" + t) { return u }
        var comps = URLComponents(string: "https://www.google.com/search")
        comps?.queryItems = [URLQueryItem(name: "q", value: t)]
        return comps?.url
    }

    private func load(_ raw: String) {
        guard let url = normalized(raw) else { return }
        showWeb()
        webView.load(URLRequest(url: url))
    }

    private func open(_ url: String, autoRead: Bool) {
        pendingAutoRead = autoRead
        load(url)
    }

    // MARK: - Düğmeler

    @objc private func backTapped() {
        if webView.canGoBack { webView.goBack() } else { showStart() }
    }

    @objc private func forwardTapped() {
        if isStart && webView.url != nil {
            showWeb()
        } else if webView.canGoForward {
            webView.goForward()
        }
    }

    @objc private func homeTapped() { showStart() }

    @objc private func reloadTapped() {
        if webView.isLoading { webView.stopLoading() } else { webView.reload() }
    }

    @objc private func readTapped() { startFastRead() }

    @objc private func listsTapped() {
        let vc = WebListViewController()
        vc.onOpen = { [weak self] url, auto in self?.open(url, autoRead: auto) }
        let nav = UINavigationController(rootViewController: vc)
        Theme.style(nav)
        present(nav, animated: true)
    }

    @objc private func pageMenuTapped() {
        guard let url = webView.url?.absoluteString else { return }
        let title = webView.title ?? ""
        let store = WebStore.shared
        let sheet = UIAlertController(title: title.isEmpty ? nil : title, message: url, preferredStyle: .actionSheet)

        sheet.addAction(UIAlertAction(title: store.contains(.bookmark, url: url) ? "Yer imini kaldır" : "Yer imi ekle",
                                      style: .default) { [weak self] _ in
            store.toggle(.bookmark, title: title, url: url)
            self?.updateToolbar()
        })
        sheet.addAction(UIAlertAction(title: store.contains(.favorite, url: url) ? "Favorilerden çıkar" : "Favorilere ekle",
                                      style: .default) { [weak self] _ in
            store.toggle(.favorite, title: title, url: url)
            self?.updateToolbar()
        })
        sheet.addAction(UIAlertAction(title: store.contains(.reading, url: url) ? "Okuma listesinden çıkar" : "Okuma listesine ekle",
                                      style: .default) { _ in
            store.toggle(.reading, title: title, url: url)
        })
        sheet.addAction(UIAlertAction(title: "Paylaş…", style: .default) { [weak self] _ in
            guard let self = self, let u = self.webView.url else { return }
            let vc = UIActivityViewController(activityItems: [u], applicationActivities: nil)
            vc.popoverPresentationController?.barButtonItem = self.starItem
            self.present(vc, animated: true)
        })
        sheet.addAction(UIAlertAction(title: "Bağlantıyı kopyala", style: .default) { _ in
            UIPasteboard.general.string = url
        })
        sheet.addAction(UIAlertAction(title: "Safari’de aç", style: .default) { [weak self] _ in
            if let u = self?.webView.url { UIApplication.shared.open(u, options: [:], completionHandler: nil) }
        })
        sheet.addAction(UIAlertAction(title: desktopMode ? "Mobil sitesi iste" : "Masaüstü sitesi iste",
                                      style: .default) { [weak self] _ in
            guard let self = self else { return }
            self.desktopMode = !self.desktopMode
            self.webView.customUserAgent = self.desktopMode ? self.desktopUA : nil
            self.webView.reload()
        })
        if !trustedHosts.isEmpty {
            sheet.addAction(UIAlertAction(title: "Güvenlik istisnalarını sıfırla", style: .destructive) { [weak self] _ in
                self?.trustedHosts.removeAll()
                UserDefaults.standard.removeObject(forKey: "trustedHosts")
            })
        }
        sheet.addAction(UIAlertAction(title: "Vazgeç", style: .cancel))
        sheet.popoverPresentationController?.barButtonItem = starItem
        present(sheet, animated: true)
    }

    // MARK: - Hızlı okuma

    private func setBusy(_ busy: Bool) {
        if busy { spinner.startAnimating() } else { spinner.stopAnimating() }
        readItem.isEnabled = !busy && !isStart
    }

    private func startFastRead() {
        guard !isStart, webView.url != nil else { return }
        setBusy(true)
        if currentIsPDF || webView.url?.pathExtension.lowercased() == "pdf" {
            readPDF()
            return
        }
        let pageURL = webView.url?.absoluteString
        webView.evaluateJavaScript(PageExtractor.script) { [weak self] result, error in
            guard let self = self else { return }
            self.setBusy(false)
            guard let json = result as? String,
                  let data = json.data(using: .utf8),
                  let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
                  let text = obj["text"] as? String else {
                self.showAlert("Metin çıkarılamadı", error?.localizedDescription ?? "Sayfadan metin alınamadı.")
                return
            }
            let title = (obj["title"] as? String) ?? ""
            let isSelection = (obj["selection"] as? Bool) ?? false
            self.finishExtraction(title: title, text: PageExtractor.clean(text),
                                  selection: isSelection, url: pageURL)
        }
    }

    /// Tarayıcıda açık PDF'yi (ör. akademik makale) indirip metnini çıkarır
    private func readPDF() {
        guard let url = webView.url else { setBusy(false); return }
        let fallbackTitle = webView.title ?? ""
        WKWebsiteDataStore.default().httpCookieStore.getAllCookies { [weak self] cookies in
            guard let self = self else { return }
            let host = url.host ?? ""
            let mine = cookies.filter { c in
                let d = c.domain.hasPrefix(".") ? String(c.domain.dropFirst()) : c.domain
                return host == d || host.hasSuffix("." + d)
            }
            var req = URLRequest(url: url)
            req.timeoutInterval = 90
            if !mine.isEmpty { req.allHTTPHeaderFields = HTTPCookie.requestHeaderFields(with: mine) }

            let task = URLSession.shared.downloadTask(with: req) { tmp, _, error in
                var text: String?
                var message = error?.localizedDescription
                if let tmp = tmp {
                    do {
                        text = try TextExtractor.extract(from: tmp)
                    } catch {
                        message = error.localizedDescription
                    }
                }
                DispatchQueue.main.async {
                    self.setBusy(false)
                    if let t = text {
                        var name = fallbackTitle
                        if name.isEmpty {
                            name = url.deletingPathExtension().lastPathComponent.removingPercentEncoding ?? "PDF"
                        }
                        self.finishExtraction(title: name, text: PageExtractor.clean(t),
                                              selection: false, url: url.absoluteString)
                    } else {
                        self.showAlert("PDF okunamadı", message ?? "Bilinmeyen hata")
                    }
                }
            }
            task.resume()
        }
    }

    private func finishExtraction(title: String, text: String, selection: Bool, url: String?) {
        let words = Library.tokenize(text)
        let host = displayText(for: webView.url)
        var name = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.isEmpty { name = host.isEmpty ? "Web sayfası" : host }
        if selection { name = "Seçim: " + name }
        name = String(name.prefix(80))
        let bookURL = selection ? nil : url

        if words.count < 60 {
            let a = UIAlertController(title: "Çok az metin bulundu",
                                      message: "Sayfadan yalnızca \(words.count) kelime okunabildi. Yine de okunsun mu?",
                                      preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "Vazgeç", style: .cancel))
            if words.count > 0 {
                a.addAction(UIAlertAction(title: "Yine de oku", style: .default) { [weak self] _ in
                    self?.openReader(title: name, text: text, words: words, url: bookURL)
                })
            }
            present(a, animated: true)
            return
        }
        openReader(title: name, text: text, words: words, url: bookURL)
    }

    private func openReader(title: String, text: String, words: [String], url: String?) {
        let book: Book
        if let u = url, let existing = Library.shared.book(forURL: u, wordCount: words.count) {
            book = existing
        } else {
            book = Library.shared.add(title: title, text: text, wordCount: words.count, url: url)
        }
        if let u = url { WebStore.shared.markRead(url: u) }
        let start = book.lastIndex >= words.count - 1 ? 0 : book.lastIndex
        navigationController?.pushViewController(ReaderViewController(book: book, words: words, start: start),
                                                 animated: true)
    }

    private func showAlert(_ title: String, _ message: String?) {
        let a = UIAlertController(title: title, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Tamam", style: .default))
        present(a, animated: true)
    }

    // MARK: - Adres çubuğu

    func textFieldDidBeginEditing(_ textField: UITextField) {
        textField.text = webView.url?.absoluteString ?? ""
        DispatchQueue.main.async { textField.selectAll(nil) }
    }

    func textFieldDidEndEditing(_ textField: UITextField) {
        updateAddress()
    }

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        let raw = textField.text ?? ""
        textField.resignFirstResponder()
        load(raw)
        return true
    }

    // MARK: - WKNavigationDelegate

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        if let url = navigationAction.request.url, let scheme = url.scheme?.lowercased(),
           !["http", "https", "about", "file", "data", "blob", "javascript"].contains(scheme) {
            // mailto:, tel:, uygulama bağlantıları vb. sistemde açılır
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            decisionHandler(.cancel)
            return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if navigationResponse.isForMainFrame {
            currentIsPDF = (navigationResponse.response.mimeType == "application/pdf")
            if !navigationResponse.canShowMIMEType, let u = navigationResponse.response.url {
                UIApplication.shared.open(u, options: [:], completionHandler: nil)
                decisionHandler(.cancel)
                return
            }
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        if isStart { showWeb() }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if let u = webView.url?.absoluteString {
            WebStore.shared.recordVisit(title: webView.title ?? "", url: u)
        }
        updateToolbar()
        if pendingAutoRead {
            pendingAutoRead = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
                self?.startFastRead()
            }
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        failed(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        failed(error)
    }

    private func failed(_ error: Error) {
        let ns = error as NSError
        if ns.domain == NSURLErrorDomain && ns.code == NSURLErrorCancelled { return }
        if ns.domain == "WebKitErrorDomain" && ns.code == 102 { return }
        pendingAutoRead = false

        let sslCodes = [NSURLErrorSecureConnectionFailed, NSURLErrorServerCertificateUntrusted,
                        NSURLErrorServerCertificateHasBadDate, NSURLErrorServerCertificateHasUnknownRoot,
                        NSURLErrorServerCertificateNotYetValid, NSURLErrorClientCertificateRejected,
                        NSURLErrorClientCertificateRequired]
        let isSSL = ns.domain == NSURLErrorDomain && sslCodes.contains(ns.code)

        var detail = "Hata kodu: \(ns.code)"
        let underlying = ns.userInfo[NSUnderlyingErrorKey] as? NSError
        if let n = ns.userInfo["_kCFStreamErrorCodeKey"] ?? underlying?.userInfo["_kCFStreamErrorCodeKey"] {
            detail += " (\(n))"
        }
        let atsInfo = Bundle.main.object(forInfoDictionaryKey: "NSAppTransportSecurity") as? [String: Any]
        let atsOff = (atsInfo?["NSAllowsArbitraryLoads"] as? Bool) == true
        detail += "\nATS istisnası: " + (atsOff ? "var" : "YOK")

        var message = ns.localizedDescription + "\n\n"
        if isSSL {
            message += "Olası nedenler:\n"
                + "• Cihazın tarih/saati yanlış olabilir.\n"
                + "• Bu iOS sürümü, sitenin güncel güvenlik ayarlarını desteklemiyor olabilir.\n"
                + "• İnternet sağlayıcısı siteyi engelliyor olabilir (tableti Wi‑Fi’de, telefonu mobil veride denersen fark ortaya çıkar).\n\n"
        }
        message += detail

        let failing = (ns.userInfo[NSURLErrorFailingURLErrorKey] as? URL) ?? webView.url
        let a = UIAlertController(title: "Sayfa açılamadı", message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Tamam", style: .cancel))
        if let u = failing {
            a.addAction(UIAlertAction(title: "Yeniden dene", style: .default) { [weak self] _ in
                self?.load(u.absoluteString)
            })
            a.addAction(UIAlertAction(title: "Safari’de aç", style: .default) { _ in
                UIApplication.shared.open(u, options: [:], completionHandler: nil)
            })
        }
        present(a, animated: true)
    }

    // MARK: - Sertifika doğrulama

    /// Sistem doğrulaması başarısız olursa kullanıcıya sorar (eski iOS'ta yeni kök sertifikalar eksik olabilir).
    func webView(_ webView: WKWebView, didReceive challenge: URLAuthenticationChallenge,
                 completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let ps = challenge.protectionSpace
        guard ps.authenticationMethod == NSURLAuthenticationMethodServerTrust, let trust = ps.serverTrust else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        var evalError: CFError?
        if SecTrustEvaluateWithError(trust, &evalError) {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        if trustedHosts.contains(ps.host) {
            completionHandler(.useCredential, URLCredential(trust: trust))
            return
        }
        trustQueue.append(TrustRequest(host: ps.host, trust: trust, handler: completionHandler))
        processTrustQueue()
    }

    private func processTrustQueue() {
        guard !trustAlertShowing, !trustQueue.isEmpty else { return }
        let req = trustQueue.removeFirst()
        if trustedHosts.contains(req.host) {
            req.handler(.useCredential, URLCredential(trust: req.trust))
            processTrustQueue()
            return
        }
        trustAlertShowing = true
        let a = UIAlertController(
            title: "Sertifika doğrulanamadı",
            message: "“\(req.host)” sitesinin sertifikası bu cihazda doğrulanamadı. Eski iOS sürümlerinde yeni kök sertifikalar eksik olabilir; ama bu, sahte bir sitenin belirtisi de olabilir.\n\nYine de bağlanılsın mı? Bu sitede şifre ya da kart bilgisi girmemeni öneririm.",
            preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Vazgeç", style: .cancel) { [weak self] _ in
            req.handler(.cancelAuthenticationChallenge, nil)
            self?.trustAlertShowing = false
            self?.processTrustQueue()
        })
        a.addAction(UIAlertAction(title: "Yine de bağlan", style: .destructive) { [weak self] _ in
            guard let self = self else { return }
            self.trustedHosts.insert(req.host)
            UserDefaults.standard.set(Array(self.trustedHosts), forKey: "trustedHosts")
            req.handler(.useCredential, URLCredential(trust: req.trust))
            self.trustAlertShowing = false
            self.processTrustQueue()
        })
        present(a, animated: true)
    }

    // MARK: - WKUIDelegate

    // target="_blank" bağlantıları aynı pencerede aç
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if navigationAction.targetFrame == nil {
            webView.load(navigationAction.request)
        }
        return nil
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Tamam", style: .default) { _ in completionHandler() })
        present(a, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "İptal", style: .cancel) { _ in completionHandler(false) })
        a.addAction(UIAlertAction(title: "Tamam", style: .default) { _ in completionHandler(true) })
        present(a, animated: true)
    }

    // MARK: - Başlangıç sayfası tablosu

    func numberOfSections(in tableView: UITableView) -> Int { return startSections.count }

    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return startSections[section].items.count
    }

    func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        return startSections[section].title
    }

    func tableView(_ tableView: UITableView, willDisplayHeaderView view: UIView, forSection section: Int) {
        (view as? UITableViewHeaderFooterView)?.textLabel?.textColor = UIColor(white: 0.6, alpha: 1)
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "start")
            ?? UITableViewCell(style: .subtitle, reuseIdentifier: "start")
        let item = startSections[indexPath.section].items[indexPath.row]
        cell.backgroundColor = UIColor(white: 0.11, alpha: 1)
        let sel = UIView()
        sel.backgroundColor = UIColor(white: 0.18, alpha: 1)
        cell.selectedBackgroundView = sel
        cell.textLabel?.text = item.title
        cell.textLabel?.textColor = .white
        cell.textLabel?.font = UIFont.systemFont(ofSize: 17, weight: .medium)
        cell.detailTextLabel?.text = (URL(string: item.url)?.host ?? item.url).replacingOccurrences(of: "www.", with: "")
        cell.detailTextLabel?.textColor = UIColor(white: 0.55, alpha: 1)
        cell.detailTextLabel?.font = UIFont.systemFont(ofSize: 13)
        return cell
    }

    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        load(startSections[indexPath.section].items[indexPath.row].url)
    }

    func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle,
                   forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete else { return }
        let sec = startSections[indexPath.section]
        WebStore.shared.remove(sec.kind, id: sec.items[indexPath.row].id)
        reloadStart()
    }
}
