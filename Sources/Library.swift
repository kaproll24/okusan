import Foundation

struct Book: Codable {
    var id: String
    var title: String
    var wordCount: Int
    var added: Date
    var opened: Date
    var lastIndex: Int
    var url: String? = nil          // web sayfasından geldiyse adresi

    var progress: Double {
        return wordCount > 1 ? Double(lastIndex) / Double(wordCount - 1) : 0
    }
}

/// İçe aktarılan metinlerin kalıcı kütüphanesi (Documents/Library)
final class Library {
    static let shared = Library()

    private(set) var books: [Book] = []
    private let dir: URL
    private var metaURL: URL { return dir.appendingPathComponent("library.json") }

    private init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        dir = docs.appendingPathComponent("Library", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        load()
        migrateOldBook()
    }

    static func tokenize(_ text: String) -> [String] {
        return text.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
    }

    private func textURL(_ id: String) -> URL {
        return dir.appendingPathComponent(id + ".txt")
    }

    private func load() {
        if let data = try? Data(contentsOf: metaURL),
           let b = try? JSONDecoder().decode([Book].self, from: data) {
            books = b
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(books) {
            try? data.write(to: metaURL, options: .atomic)
        }
    }

    @discardableResult
    func add(title: String, text: String, wordCount: Int, url: String? = nil) -> Book {
        let id = UUID().uuidString
        try? text.write(to: textURL(id), atomically: true, encoding: .utf8)
        let now = Date()
        let b = Book(id: id, title: title, wordCount: wordCount, added: now, opened: now, lastIndex: 0, url: url)
        books.insert(b, at: 0)
        save()
        return b
    }

    func words(for book: Book) -> [String] {
        guard let s = try? String(contentsOf: textURL(book.id), encoding: .utf8) else { return [] }
        return Library.tokenize(s)
    }

    func book(id: String) -> Book? {
        return books.first(where: { $0.id == id })
    }

    /// Aynı web adresinden daha önce eklenmiş kitap (kelime sayısı aynıysa ilerleme korunur)
    func book(forURL url: String, wordCount: Int) -> Book? {
        return books.first(where: { $0.url == url && $0.wordCount == wordCount })
    }

    func setProgress(id: String, index: Int) {
        guard let i = books.firstIndex(where: { $0.id == id }) else { return }
        books[i].lastIndex = max(0, index)
        books[i].opened = Date()
        save()
    }

    func delete(id: String) {
        try? FileManager.default.removeItem(at: textURL(id))
        books.removeAll(where: { $0.id == id })
        save()
    }

    // Önceki sürümde tek metin olarak saklanan kitabı kütüphaneye taşı
    private func migrateOldBook() {
        guard books.isEmpty else { return }
        let old = dir.deletingLastPathComponent().appendingPathComponent("current.txt")
        guard let text = try? String(contentsOf: old, encoding: .utf8), !text.isEmpty else { return }
        let d = UserDefaults.standard
        let title = d.string(forKey: "title") ?? ""
        let count = Library.tokenize(text).count
        let b = add(title: title.isEmpty ? "Önceki metin" : title, text: text, wordCount: count)
        setProgress(id: b.id, index: d.integer(forKey: "index"))
        try? FileManager.default.removeItem(at: old)
    }
}
