import UIKit

extension UIColor {
    convenience init(hex: String) {
        let v = UInt64(hex, radix: 16) ?? 0
        self.init(red: CGFloat((v >> 16) & 0xFF) / 255,
                  green: CGFloat((v >> 8) & 0xFF) / 255,
                  blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }

    var hex: String {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return String(format: "%02X%02X%02X", Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()))
    }

    var luminance: CGFloat {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        getRed(&r, green: &g, blue: &b, alpha: &a)
        return 0.299 * r + 0.587 * g + 0.114 * b
    }
}

/// Uygulamanın genel (koyu) görünümü
enum Theme {
    static let accent = UIColor(red: 1, green: 0.27, blue: 0.27, alpha: 1)

    static func style(_ nav: UINavigationController,
                      bg: UIColor = .black, fg: UIColor = .white,
                      tint: UIColor = Theme.accent, light: Bool = false) {
        let bar = nav.navigationBar
        bar.barStyle = light ? .default : .black
        bar.isTranslucent = false
        bar.barTintColor = bg
        bar.tintColor = tint
        bar.titleTextAttributes = [.foregroundColor: fg]
        if #available(iOS 13.0, *) {
            let a = UINavigationBarAppearance()
            a.configureWithOpaqueBackground()
            a.backgroundColor = bg
            a.titleTextAttributes = [.foregroundColor: fg]
            bar.standardAppearance = a
            bar.scrollEdgeAppearance = a
        }

        // Alt araç çubuğu (kütüphane ve tarayıcıda kullanılır)
        let tb: UIToolbar = nav.toolbar
        tb.barStyle = light ? .default : .black
        tb.isTranslucent = false
        tb.barTintColor = bg
        tb.tintColor = tint
        if #available(iOS 13.0, *) {
            let ta = UIToolbarAppearance()
            ta.configureWithOpaqueBackground()
            ta.backgroundColor = bg
            tb.standardAppearance = ta
            if #available(iOS 15.0, *) {
                tb.scrollEdgeAppearance = ta
            }
        }
    }
}

extension Theme {
    /// Ekranların kendi içinde taşıdığı alt araç çubuğunu koyu temaya uydurur
    static func styleToolbar(_ tb: UIToolbar, bg: UIColor = .black,
                             tint: UIColor = Theme.accent, light: Bool = false) {
        tb.barStyle = light ? .default : .black
        tb.isTranslucent = false
        tb.barTintColor = bg
        tb.tintColor = tint
        if #available(iOS 13.0, *) {
            let a = UIToolbarAppearance()
            a.configureWithOpaqueBackground()
            a.backgroundColor = bg
            tb.standardAppearance = a
            tb.compactAppearance = a
            if #available(iOS 15.0, *) {
                tb.scrollEdgeAppearance = a
                tb.compactScrollEdgeAppearance = a
            }
        }
    }
}

/// Okuma ekranının renkleri (tema, yazı opaklığı, vurgu harfi)
enum ReadingTheme {
    struct Preset {
        let name: String
        let bg: UIColor
        let fg: UIColor
    }

    static let presets: [Preset] = [
        Preset(name: "Siyah", bg: UIColor(hex: "000000"), fg: UIColor(hex: "FFFFFF")),
        Preset(name: "Beyaz", bg: UIColor(hex: "FFFFFF"), fg: UIColor(hex: "000000")),
        Preset(name: "Bej", bg: UIColor(hex: "E8DDB5"), fg: UIColor(hex: "2B2418")),
        Preset(name: "Mavi", bg: UIColor(hex: "3333BB"), fg: UIColor(hex: "FFFFFF")),
        Preset(name: "Sarı", bg: UIColor(hex: "F8EE22"), fg: UIColor(hex: "000000")),
        Preset(name: "Gece", bg: UIColor(hex: "140000"), fg: UIColor(hex: "B33A3A"))
    ]

    /// Vurgu harfi için renk seçenekleri (en sonda "yok" seçeneği ayrıca var)
    static let highlightColors: [(name: String, color: UIColor)] = [
        ("Kırmızı", UIColor(hex: "FF4545")),
        ("Turuncu", UIColor(hex: "FF9500")),
        ("Amber", UIColor(hex: "FFC400")),
        ("Sarı", UIColor(hex: "FFEB3B")),
        ("Limon", UIColor(hex: "A6E22E")),
        ("Yeşil", UIColor(hex: "30D158")),
        ("Turkuaz", UIColor(hex: "00C7BE")),
        ("Cam göbeği", UIColor(hex: "32D4F5")),
        ("Mavi", UIColor(hex: "2F80FF")),
        ("İndigo", UIColor(hex: "5E5CE6")),
        ("Mor", UIColor(hex: "AF52DE")),
        ("Pembe", UIColor(hex: "FF5C9E")),
        ("Kahverengi", UIColor(hex: "A2845E"))
    ]

    static var customIndex: Int { return presets.count }

    static var themeIndex: Int { return max(0, min(Store.themeIndex, presets.count)) }
    static var isCustom: Bool { return themeIndex == presets.count }

    static var background: UIColor {
        return isCustom ? UIColor(hex: Store.customBg) : presets[themeIndex].bg
    }
    /// Opaklık uygulanmamış yazı rengi
    static var baseText: UIColor {
        return isCustom ? UIColor(hex: Store.customFg) : presets[themeIndex].fg
    }
    static var opacity: CGFloat { return CGFloat(max(0.15, min(Store.textOpacity, 1))) }

    static var text: UIColor { return baseText.withAlphaComponent(opacity) }

    private static var highlightBase: UIColor? {
        let i = Store.highlightIndex
        return (i >= 0 && i < highlightColors.count) ? highlightColors[i].color : nil
    }
    /// Vurgulanan harfin rengi (vurgu kapalıysa diğer harflerle aynı)
    static var highlight: UIColor {
        if let c = highlightBase { return c.withAlphaComponent(opacity) }
        return text
    }
    /// Düğme / kaydırıcı rengi
    static var tint: UIColor { return highlightBase ?? baseText }
    static var dim: UIColor { return baseText.withAlphaComponent(0.55) }
    static var isLight: Bool { return background.luminance > 0.6 }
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
    // Renkler
    static var themeIndex: Int {
        get { return d.integer(forKey: "themeIndex") }
        set { d.set(newValue, forKey: "themeIndex") }
    }
    static var customBg: String {
        get { return d.string(forKey: "customBg") ?? "000000" }
        set { d.set(newValue, forKey: "customBg") }
    }
    static var customFg: String {
        get { return d.string(forKey: "customFg") ?? "FFFFFF" }
        set { d.set(newValue, forKey: "customFg") }
    }
    static var textOpacity: Double {
        get { return d.object(forKey: "textOpacity") == nil ? 1.0 : d.double(forKey: "textOpacity") }
        set { d.set(newValue, forKey: "textOpacity") }
    }
    /// 0...12: vurgu rengi, -1: vurgu yok
    static var highlightIndex: Int {
        get { return d.object(forKey: "highlightIndex") == nil ? 0 : d.integer(forKey: "highlightIndex") }
        set { d.set(newValue, forKey: "highlightIndex") }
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
