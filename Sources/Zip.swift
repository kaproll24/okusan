import Foundation
import Compression

/// Minimal ZIP okuyucu (DOCX ve EPUB için). Sadece okuma; stored ve deflate destekler.
final class ZipArchive {
    private struct Entry {
        let method: Int
        let compSize: Int
        let size: Int
        let offset: Int
    }

    private let data: Data
    private var entries: [String: Entry] = [:]

    init?(data: Data) {
        self.data = Data(data)
        if !parseDirectory() { return nil }
    }

    func has(_ name: String) -> Bool { return entries[name] != nil }

    private func u16(_ o: Int) -> Int { return Int(data[o]) | (Int(data[o + 1]) << 8) }
    private func u32(_ o: Int) -> Int { return u16(o) | (u16(o + 2) << 16) }

    private func parseDirectory() -> Bool {
        let n = data.count
        guard n >= 22 else { return false }
        var eocd = -1
        var i = n - 22
        let stop = max(0, n - 22 - 65535)
        while i >= stop {
            if data[i] == 0x50, data[i + 1] == 0x4B, data[i + 2] == 0x05, data[i + 3] == 0x06 {
                eocd = i
                break
            }
            i -= 1
        }
        guard eocd >= 0 else { return false }
        let count = u16(eocd + 10)
        var p = u32(eocd + 16)
        for _ in 0..<count {
            guard p + 46 <= n, u32(p) == 0x02014B50 else { break }
            let method = u16(p + 10)
            let comp = u32(p + 20)
            let size = u32(p + 24)
            let nameLen = u16(p + 28)
            let extraLen = u16(p + 30)
            let commentLen = u16(p + 32)
            let offset = u32(p + 42)
            guard p + 46 + nameLen <= n else { break }
            let nameData = data.subdata(in: (p + 46)..<(p + 46 + nameLen))
            if let name = String(data: nameData, encoding: .utf8) {
                entries[name] = Entry(method: method, compSize: comp, size: size, offset: offset)
            }
            p += 46 + nameLen + extraLen + commentLen
        }
        return !entries.isEmpty
    }

    func read(_ name: String) -> Data? {
        guard let e = entries[name] else { return nil }
        let o = e.offset
        guard o + 30 <= data.count, u32(o) == 0x04034B50 else { return nil }
        let start = o + 30 + u16(o + 26) + u16(o + 28)
        guard start + e.compSize <= data.count else { return nil }
        if e.compSize == 0 { return Data() }
        let comp = data.subdata(in: start..<(start + e.compSize))
        switch e.method {
        case 0: return comp
        case 8: return inflate(comp, size: e.size)
        default: return nil
        }
    }

    private func inflate(_ src: Data, size: Int) -> Data? {
        guard size > 0 else { return Data() }
        var dst = Data(count: size)
        let written: Int = dst.withUnsafeMutableBytes { (dp: UnsafeMutableRawBufferPointer) -> Int in
            return src.withUnsafeBytes { (sp: UnsafeRawBufferPointer) -> Int in
                guard let d = dp.bindMemory(to: UInt8.self).baseAddress,
                      let s = sp.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(d, size, s, src.count, nil, COMPRESSION_ZLIB)
            }
        }
        return written > 0 ? Data(dst.prefix(written)) : nil
    }
}
