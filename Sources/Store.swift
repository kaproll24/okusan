import Foundation

enum Store {
    private static let d = UserDefaults.standard

    private static var textURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("current.txt")
    }

    // Büyük kitaplar için metin dosyada tutulur
    static var text: String {
        get {
            if let s = try? String(contentsOf: textURL, encoding: .utf8) { return s }
            return d.string(forKey: "text") ?? ""
        }
        set {
            try? newValue.write(to: textURL, atomically: true, encoding: .utf8)
        }
    }
    static var title: String {
        get { return d.string(forKey: "title") ?? "" }
        set { d.set(newValue, forKey: "title") }
    }
    static var index: Int {
        get { return d.integer(forKey: "index") }
        set { d.set(newValue, forKey: "index") }
    }
    static var wpm: Int {
        get { let v = d.integer(forKey: "wpm"); return v == 0 ? 300 : v }
        set { d.set(newValue, forKey: "wpm") }
    }
    static var offset: Double {
        get { return d.double(forKey: "offset") }
        set { d.set(newValue, forKey: "offset") }
    }
}
