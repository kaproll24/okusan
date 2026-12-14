import UIKit

enum Theme {
    static let accent = UIColor(red: 1, green: 0.27, blue: 0.27, alpha: 1)

    static func style(_ nav: UINavigationController) {
        let bar = nav.navigationBar
        bar.barStyle = .black
        bar.isTranslucent = false
        bar.barTintColor = .black
        bar.tintColor = accent
        bar.titleTextAttributes = [.foregroundColor: UIColor.white]
        if #available(iOS 13.0, *) {
            let a = UINavigationBarAppearance()
            a.configureWithOpaqueBackground()
            a.backgroundColor = .black
            a.titleTextAttributes = [.foregroundColor: UIColor.white]
            bar.standardAppearance = a
            bar.scrollEdgeAppearance = a
        }
    }
}

enum Store {
    private static let d = UserDefaults.standard

    static var wpm: Int {
        get { let v = d.integer(forKey: "wpm"); return v == 0 ? 300 : v }
        set { d.set(newValue, forKey: "wpm") }
    }
    // Kelimenin yatay / dikey kaydırması
    static var offset: Double {
        get { return d.double(forKey: "offset") }
        set { d.set(newValue, forKey: "offset") }
    }
    static var offsetY: Double {
        get { return d.double(forKey: "offsetY") }
        set { d.set(newValue, forKey: "offsetY") }
    }
    static var fontFamily: String {
        get { return d.string(forKey: "fontFamily") ?? "Sistem" }
        set { d.set(newValue, forKey: "fontFamily") }
    }
    static var weightIndex: Int {
        get { return d.object(forKey: "weightIndex") == nil ? 2 : d.integer(forKey: "weightIndex") }
        set { d.set(newValue, forKey: "weightIndex") }
    }
    static var sizeScale: Double {
        get { let v = d.double(forKey: "sizeScale"); return v == 0 ? 1.0 : v }
        set { d.set(newValue, forKey: "sizeScale") }
    }
}

enum Appearance {
    static let weights: [(name: String, value: UIFont.Weight)] = [
        ("Hafif", .light), ("Normal", .regular), ("Orta", .medium), ("Kalın", .bold), ("Çok kalın", .black)
    ]

    private static let candidates = [
        "Georgia", "Palatino", "Iowan Old Style", "Charter", "Times New Roman", "Baskerville",
        "Hoefler Text", "Cochin", "Didot", "Avenir Next", "Avenir", "Helvetica Neue", "Gill Sans",
        "Optima", "Futura", "Verdana", "Trebuchet MS", "Courier New", "Menlo", "American Typewriter"
    ]

    /// Cihazda gerçekten var olan yazı tipi aileleri
    static let families: [String] = {
        let all = UIFont.familyNames
        return ["Sistem"] + candidates.filter { all.contains($0) }
    }()

    static func font(size: CGFloat) -> UIFont {
        return font(family: Store.fontFamily, size: size)
    }

    static func font(family: String, size: CGFloat) -> UIFont {
        let i = max(0, min(Store.weightIndex, weights.count - 1))
        let w = weights[i].value
        if family == "Sistem" { return UIFont.systemFont(ofSize: size, weight: w) }
        let traits: [UIFontDescriptor.TraitKey: Any] = [.weight: w.rawValue]
        let desc = UIFontDescriptor(fontAttributes: [.family: family, .traits: traits])
        let f = UIFont(descriptor: desc, size: size)
        if f.familyName == family { return f }
        return UIFont(name: family, size: size) ?? UIFont.systemFont(ofSize: size, weight: w)
    }
}
