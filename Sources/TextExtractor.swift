import UIKit
import PDFKit

struct ImportError: LocalizedError {
    let message: String
    var errorDescription: String? { return message }
}

enum TextExtractor {

    /// Dosya türünü uzantıya değil içeriğe bakarak anlar.
    static func extract(from url: URL) throws -> String {
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        guard data.count > 4 else { throw ImportError(message: "Dosya boş.") }
        let head = [UInt8](data.prefix(8))
        var text: String?

        if head.starts(with: [0x25, 0x50, 0x44, 0x46]) {                 // %PDF
            text = try pdfText(url)
        } else if head.starts(with: [0x50, 0x4B]) {                      // ZIP
            guard let zip = ZipArchive(data: data) else {
                throw ImportError(message: "Arşiv dosyası açılamadı.")
            }
            if zip.has("META-INF/container.xml") {
                text = EPUBReader.text(from: zip)
            } else if zip.has("word/document.xml") {
                text = DocxReader.text(from: zip)
            } else {
                throw ImportError(message: "Bu dosya türü desteklenmiyor. PDF, EPUB, DOCX, DOC, RTF ve TXT desteklenir.")
            }
        } else if head.starts(with: [0xD0, 0xCF, 0x11, 0xE0]) {          // OLE2 (.doc)
            text = DocReader.text(from: data)
            if text == nil {
                throw ImportError(message: "DOC dosyası okunamadı (şifreli ya da bozuk olabilir). DOCX olarak kaydedip tekrar dene.")
            }
        } else if head.starts(with: [0x7B, 0x5C, 0x72, 0x74, 0x66]) {    // {\rtf
            text = rtfText(data)
        } else {
            text = plainText(data)
            if text == nil {
                throw ImportError(message: "Bu dosya türü desteklenmiyor. PDF, EPUB, DOCX, DOC, RTF ve TXT desteklenir.")
            }
        }

        guard let t = text?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else {
            throw ImportError(message: "Dosyadan metin çıkarılamadı. Taranmış (resim) bir PDF olabilir.")
        }
        return t
    }

    private static func pdfText(_ url: URL) throws -> String {
        guard let doc = PDFDocument(url: url) else { throw ImportError(message: "PDF açılamadı.") }
        if doc.isLocked { throw ImportError(message: "PDF şifreli.") }
        var s = ""
        for i in 0..<doc.pageCount {
            if let p = doc.page(at: i)?.string {
                s += p
                s += "\n"
            }
        }
        // Satır sonunda tireyle bölünmüş kelimeleri birleştir
        s = s.replacingOccurrences(of: "(\\p{L})-[ \\t]*\\n[ \\t]*(\\p{Ll})", with: "$1$2",
                                   options: .regularExpression)
        return s
    }

    private static func rtfText(_ data: Data) -> String? {
        var result: String?
        let work = {
            if let a = try? NSAttributedString(data: data,
                                               options: [.documentType: NSAttributedString.DocumentType.rtf],
                                               documentAttributes: nil) {
                result = a.string
            }
        }
        if Thread.isMainThread { work() } else { DispatchQueue.main.sync(execute: work) }
        return result
    }

    private static func plainText(_ data: Data) -> String? {
        let head = [UInt8](data.prefix(2))
        if head == [0xFF, 0xFE] || head == [0xFE, 0xFF] {
            return String(data: data, encoding: .utf16)
        }
        if data.prefix(4000).contains(0) { return nil }
        return String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .windowsCP1254)
            ?? String(data: data, encoding: .isoLatin1)
    }
}

// MARK: - DOCX

enum DocxReader {
    static func text(from zip: ZipArchive) -> String? {
        guard let xml = zip.read("word/document.xml") else { return nil }
        let p = DocxParser()
        return p.parse(xml)
    }
}

private final class DocxParser: NSObject, XMLParserDelegate {
    private var out = ""
    private var inText = false

    func parse(_ data: Data) -> String {
        let p = XMLParser(data: data)
        p.delegate = self
        p.parse()
        return out
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        switch elementName {
        case "w:t": inText = true
        case "w:tab": out += " "
        case "w:br", "w:cr": out += "\n"
        default: break
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?) {
        if elementName == "w:t" { inText = false }
        if elementName == "w:p" { out += "\n" }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inText { out += string }
    }
}

// MARK: - EPUB

enum EPUBReader {
    static func text(from zip: ZipArchive) -> String? {
        guard let cdata = zip.read("META-INF/container.xml") else { return nil }
        let cp = EPUBContainerParser()
        let xp = XMLParser(data: cdata)
        xp.delegate = cp
        xp.parse()
        guard let rootPath = cp.rootPath, let opfData = zip.read(rootPath) else { return nil }

        let op = OPFParser()
        let ox = XMLParser(data: opfData)
        ox.delegate = op
        ox.parse()

        let base = (rootPath as NSString).deletingLastPathComponent
        var result = ""
        for id in op.spine {
            guard let href = op.manifest[id] else { continue }
            let path = resolve(base: base, href: href)
            guard let data = zip.read(path) else { continue }
            let html = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? ""
            result += htmlToText(html)
            result += "\n\n"
        }
        return result
    }

    private static func resolve(base: String, href: String) -> String {
        let clean = href.components(separatedBy: "#")[0]
        let h = clean.removingPercentEncoding ?? clean
        var parts: [String] = base.isEmpty ? [] : base.split(separator: "/").map(String.init)
        for c in h.split(separator: "/") {
            if c == ".." {
                if !parts.isEmpty { parts.removeLast() }
            } else if c != "." {
                parts.append(String(c))
            }
        }
        return parts.joined(separator: "/")
    }

    static func htmlToText(_ html: String) -> String {
        var s = html
        let opts: NSString.CompareOptions = [.regularExpression, .caseInsensitive]
        s = s.replacingOccurrences(of: "<head[\\s\\S]*?</head>", with: " ", options: opts)
        s = s.replacingOccurrences(of: "<script[\\s\\S]*?</script>", with: " ", options: opts)
        s = s.replacingOccurrences(of: "<style[\\s\\S]*?</style>", with: " ", options: opts)
        s = s.replacingOccurrences(of: "<(/p|/div|br|/h[1-6]|/li|/tr)[^>]*>", with: "\n", options: opts)
        s = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        return decodeEntities(s)
    }

    private static func decodeEntities(_ s: String) -> String {
        guard s.contains("&") else { return s }
        let named: [String: String] = [
            "amp": "&", "lt": "<", "gt": ">", "quot": "\"", "apos": "'", "nbsp": " ",
            "ndash": "–", "mdash": "—", "hellip": "…", "rsquo": "’", "lsquo": "‘",
            "ldquo": "“", "rdquo": "”", "laquo": "«", "raquo": "»"
        ]
        guard let re = try? NSRegularExpression(pattern: "&(#[xX][0-9A-Fa-f]+|#[0-9]+|[A-Za-z]+);") else { return s }
        let ns = s as NSString
        var result = ""
        var last = 0
        for m in re.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
            result += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let token = ns.substring(with: m.range(at: 1))
            var rep: String?
            if token.hasPrefix("#x") || token.hasPrefix("#X") {
                if let v = UInt32(token.dropFirst(2), radix: 16), let u = Unicode.Scalar(v) { rep = String(Character(u)) }
            } else if token.hasPrefix("#") {
                if let v = UInt32(token.dropFirst(1)), let u = Unicode.Scalar(v) { rep = String(Character(u)) }
            } else {
                rep = named[token]
            }
            result += rep ?? ns.substring(with: m.range)
            last = m.range.location + m.range.length
        }
        result += ns.substring(from: last)
        return result
    }
}

private final class EPUBContainerParser: NSObject, XMLParserDelegate {
    var rootPath: String?
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        if rootPath == nil, elementName.hasSuffix("rootfile") {
            rootPath = attributeDict["full-path"]
        }
    }
}

private final class OPFParser: NSObject, XMLParserDelegate {
    var manifest: [String: String] = [:]
    var spine: [String] = []
    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        let name = elementName.components(separatedBy: ":").last ?? elementName
        if name == "item", let id = attributeDict["id"], let href = attributeDict["href"] {
            manifest[id] = href
        } else if name == "itemref", let idref = attributeDict["idref"] {
            spine.append(idref)
        }
    }
}
