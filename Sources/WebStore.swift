import Foundation

enum WebKind { case bookmark, favorite, reading, history }

struct WebItem: Codable {
    var id: String
    var title: String
    var url: String
    var date: Date
    var isRead: Bool
}

/// Yer imleri, favoriler, okuma listesi ve geçmiş (Documents/web.json)
final class WebStore {
    static let shared = WebStore()

    private struct Payload: Codable {
        var bookmarks: [WebItem] = []
        var favorites: [WebItem] = []
        var reading: [WebItem] = []
        var history: [WebItem] = []
    }

    private var data = Payload()
    private let fileURL: URL

    private init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        fileURL = docs.appendingPathComponent("web.json")
        if let d = try? Data(contentsOf: fileURL),
           let p = try? JSONDecoder().decode(Payload.self, from: d) {
            data = p
        }
    }

    /// Adresleri karşılaştırmak için sadeleştirir (# kısmı ve sondaki / yok sayılır)
    static func key(_ s: String) -> String {
        var t = s
        if let i = t.firstIndex(of: "#") { t = String(t[..<i]) }
        while t.hasSuffix("/") { t.removeLast() }
        return t.lowercased()
    }

    func items(_ kind: WebKind) -> [WebItem] {
        switch kind {
        case .bookmark: return data.bookmarks
        case .favorite: return data.favorites
        case .reading: return data.reading
        case .history: return data.history
        }
    }

    private func mutate(_ kind: WebKind, _ change: (inout [WebItem]) -> Void) {
        switch kind {
        case .bookmark: change(&data.bookmarks)
        case .favorite: change(&data.favorites)
        case .reading: change(&data.reading)
        case .history: change(&data.history)
        }
        save()
    }

    private func save() {
        if let d = try? JSONEncoder().encode(data) {
            try? d.write(to: fileURL, options: .atomic)
        }
    }

    func contains(_ kind: WebKind, url: String) -> Bool {
        let k = WebStore.key(url)
        return items(kind).contains(where: { WebStore.key($0.url) == k })
    }

    func add(_ kind: WebKind, title: String, url: String) {
        let k = WebStore.key(url)
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = t.isEmpty ? (URL(string: url)?.host ?? url) : t
        let item = WebItem(id: UUID().uuidString, title: name, url: url, date: Date(), isRead: false)
        mutate(kind) { list in
            list.removeAll(where: { WebStore.key($0.url) == k })
            list.insert(item, at: 0)
            if kind == .history && list.count > 300 {
                list.removeLast(list.count - 300)
            }
        }
    }

    /// Ekliyse çıkarır, yoksa ekler. Yeni durumu (eklendi mi) döndürür.
    @discardableResult
    func toggle(_ kind: WebKind, title: String, url: String) -> Bool {
        if contains(kind, url: url) {
            let k = WebStore.key(url)
            mutate(kind) { $0.removeAll(where: { WebStore.key($0.url) == k }) }
            return false
        }
        add(kind, title: title, url: url)
        return true
    }

    func remove(_ kind: WebKind, id: String) {
        mutate(kind) { $0.removeAll(where: { $0.id == id }) }
    }

    func setRead(id: String, read: Bool) {
        mutate(.reading) { list in
            for i in list.indices where list[i].id == id { list[i].isRead = read }
        }
    }

    /// Okuma listesindeki sayfa hızlı okunduysa "okundu" işaretle
    func markRead(url: String) {
        let k = WebStore.key(url)
        mutate(.reading) { list in
            for i in list.indices where WebStore.key(list[i].url) == k { list[i].isRead = true }
        }
    }

    func recordVisit(title: String, url: String) {
        guard url.hasPrefix("http") else { return }
        add(.history, title: title, url: url)
    }

    func clearHistory() {
        mutate(.history) { $0.removeAll() }
    }
}
