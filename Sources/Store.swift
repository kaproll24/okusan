import Foundation

enum Store {
    private static let d = UserDefaults.standard

    static var text: String {
        get { return d.string(forKey: "text") ?? "" }
        set { d.set(newValue, forKey: "text") }
    }
    static var index: Int {
        get { return d.integer(forKey: "index") }
        set { d.set(newValue, forKey: "index") }
    }
    static var wpm: Int {
        get { let v = d.integer(forKey: "wpm"); return v == 0 ? 300 : v }
        set { d.set(newValue, forKey: "wpm") }
    }
}
