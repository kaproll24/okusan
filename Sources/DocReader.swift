import Foundation

private func rd16(_ d: Data, _ o: Int) -> Int {
    let i = d.startIndex + o
    return Int(d[i]) | (Int(d[i + 1]) << 8)
}
private func rd32(_ d: Data, _ o: Int) -> Int {
    return rd16(d, o) | (rd16(d, o + 2) << 16)
}

/// OLE2 / Compound File okuyucu
private final class CFB {
    private struct DirEntry {
        let name: String
        let type: Int
        let start: Int
        let size: Int
    }

    private let d: Data
    private let endMark = 0xFFFFFFFA
    private var sectorSize = 512
    private var miniSize = 64
    private var miniCutoff = 4096
    private var fat: [Int] = []
    private var miniFat: [Int] = []
    private var miniStream = Data()
    private var dirs: [DirEntry] = []

    init?(data: Data) {
        d = Data(data)
        guard d.count > 512, rd32(d, 0) == 0xE011CFD0, rd32(d, 4) == 0xE11AB1A1 else { return nil }
        let s = rd16(d, 0x1E)
        let m = rd16(d, 0x20)
        guard s >= 7 && s <= 16, m >= 4 && m <= 12 else { return nil }
        sectorSize = 1 << s
        miniSize = 1 << m
        miniCutoff = rd32(d, 0x38)
        let dirStart = rd32(d, 0x30)
        let miniFatStart = rd32(d, 0x3C)
        let difatStart = rd32(d, 0x44)
        let numDifat = rd32(d, 0x48)

        var fatSectors: [Int] = []
        for i in 0..<109 {
            let v = rd32(d, 0x4C + i * 4)
            if v < endMark { fatSectors.append(v) }
        }
        var next = difatStart
        var rounds = 0
        while next < endMark, rounds <= numDifat {
            guard let sec = sector(next) else { break }
            let per = sectorSize / 4 - 1
            for i in 0..<per {
                let v = rd32(sec, i * 4)
                if v < endMark { fatSectors.append(v) }
            }
            next = rd32(sec, per * 4)
            rounds += 1
        }
        for fs in fatSectors {
            guard let sec = sector(fs) else { continue }
            for i in 0..<(sectorSize / 4) { fat.append(rd32(sec, i * 4)) }
        }

        let dirData = readRegular(dirStart, size: nil)
        var o = 0
        while o + 128 <= dirData.count {
            let nameLen = rd16(dirData, o + 0x40)
            let type = Int(dirData[o + 0x42])
            var name = ""
            if nameLen >= 2 && nameLen <= 64 {
                let nd = dirData.subdata(in: o..<(o + nameLen - 2))
                name = String(data: nd, encoding: .utf16LittleEndian) ?? ""
            }
            dirs.append(DirEntry(name: name, type: type,
                                 start: rd32(dirData, o + 0x74), size: rd32(dirData, o + 0x78)))
            o += 128
        }
        if let r = dirs.first, r.type == 5 {
            miniStream = readRegular(r.start, size: r.size)
        }
        let mf = readRegular(miniFatStart, size: nil)
        for i in 0..<(mf.count / 4) { miniFat.append(rd32(mf, i * 4)) }
    }

    private func sector(_ sid: Int) -> Data? {
        let start = (sid + 1) * sectorSize
        guard sid >= 0, start + sectorSize <= d.count else { return nil }
        return d.subdata(in: start..<(start + sectorSize))
    }

    private func chain(_ start: Int, fat table: [Int]) -> [Int] {
        var out: [Int] = []
        var cur = start
        while cur < endMark, cur < table.count, out.count <= table.count {
            out.append(cur)
            cur = table[cur]
        }
        return out
    }

    private func readRegular(_ start: Int, size: Int?) -> Data {
        var out = Data()
        for sid in chain(start, fat: fat) {
            if let s = sector(sid) { out.append(s) }
        }
        if let size = size, size < out.count { return Data(out.prefix(size)) }
        return out
    }

    func stream(named name: String) -> Data? {
        guard let e = dirs.first(where: { $0.type == 2 && $0.name == name }) else { return nil }
        if e.size < miniCutoff {
            var out = Data()
            for sid in chain(e.start, fat: miniFat) {
                let s = sid * miniSize
                if s + miniSize <= miniStream.count {
                    out.append(miniStream.subdata(in: s..<(s + miniSize)))
                }
            }
            return out.count > e.size ? Data(out.prefix(e.size)) : out
        }
        return readRegular(e.start, size: e.size)
    }
}

/// Eski Word (.doc, Word 97-2003) metin çıkarıcı
enum DocReader {
    static func text(from data: Data) -> String? {
        guard let cfb = CFB(data: data),
              let wd = cfb.stream(named: "WordDocument"),
              wd.count > 0x1AA else { return nil }
        guard rd16(wd, 0) == 0xA5EC else { return nil }
        let flags = rd16(wd, 0x0A)
        if flags & 0x0100 != 0 { return nil }   // şifreli
        let tableName = (flags & 0x0200) != 0 ? "1Table" : "0Table"
        guard let table = cfb.stream(named: tableName) else { return nil }

        let ccpText = rd32(wd, 0x4C)
        let fcClx = rd32(wd, 0x1A2)
        let lcbClx = rd32(wd, 0x1A6)
        guard lcbClx > 4, fcClx + lcbClx <= table.count else { return nil }

        var p = fcClx
        let end = fcClx + lcbClx
        var plc = -1
        var plcLen = 0
        while p + 5 <= end {
            let t = Int(table[p])
            if t == 1 {
                p += 3 + rd16(table, p + 1)
            } else if t == 2 {
                plcLen = rd32(table, p + 1)
                plc = p + 5
                break
            } else {
                return nil
            }
        }
        guard plc >= 0, plc + plcLen <= table.count else { return nil }
        let n = (plcLen - 4) / 12
        guard n > 0 else { return nil }

        var raw = ""
        for i in 0..<n {
            let cpStart = rd32(table, plc + i * 4)
            let cpEnd = rd32(table, plc + (i + 1) * 4)
            if cpStart >= ccpText { break }
            let len = min(cpEnd, ccpText) - cpStart
            guard len > 0 else { continue }
            let fcRaw = rd32(table, plc + (n + 1) * 4 + i * 8 + 2)
            let compressed = (fcRaw & 0x40000000) != 0
            let fc = fcRaw & 0x3FFFFFFF
            if compressed {
                let off = fc / 2
                guard off + len <= wd.count else { continue }
                let bytes = wd.subdata(in: off..<(off + len))
                raw += String(data: bytes, encoding: .windowsCP1252)
                    ?? String(data: bytes, encoding: .isoLatin1) ?? ""
            } else {
                let off = fc
                guard off + 2 * len <= wd.count else { continue }
                let bytes = wd.subdata(in: off..<(off + 2 * len))
                raw += String(data: bytes, encoding: .utf16LittleEndian) ?? ""
            }
        }

        // Kontrol karakterlerini ve alan kodlarını (HYPERLINK vb.) temizle
        var out = String.UnicodeScalarView()
        var fields: [Bool] = []
        for u in raw.unicodeScalars {
            switch u.value {
            case 0x13:
                fields.append(true)
            case 0x14:
                if !fields.isEmpty { fields[fields.count - 1] = false }
            case 0x15:
                if !fields.isEmpty { fields.removeLast() }
            default:
                if fields.contains(true) { continue }
                switch u.value {
                case 0x0D, 0x0B, 0x0C, 0x07: out.append("\n")
                case 0x09: out.append(" ")
                case 0..<0x20: continue
                default: out.append(u)
                }
            }
        }
        return String(out)
    }
}
