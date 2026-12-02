import Foundation

/// A slow reference UTF-8 decoder, written from the well-formed byte sequence table of the Unicode standard
/// (Table 3-7), and the decoding outcome clauses 1.1 to 1.5 describe.
enum UTF8Oracle {
    /// The scalars of `bytes`, or nil when they aren't well-formed UTF-8.
    static func scalars(_ bytes: [UInt8]) -> [UInt32]? {
        var result: [UInt32] = []
        var i = 0
        func cont(_ index: Int, _ range: ClosedRange<UInt8> = 0x80 ... 0xBF) -> Bool {
            index < bytes.count && range.contains(bytes[index])
        }
        while i < bytes.count {
            let b = bytes[i]
            switch b {
            case 0x00 ... 0x7F:
                result.append(UInt32(b)); i += 1
            case 0xC2 ... 0xDF:
                guard cont(i + 1) else { return nil }
                result.append(UInt32(b & 0x1F) << 6 | UInt32(bytes[i + 1] & 0x3F)); i += 2
            case 0xE0 ... 0xEF:
                let second: ClosedRange<UInt8> = b == 0xE0 ? 0xA0 ... 0xBF : b == 0xED ? 0x80 ... 0x9F : 0x80 ... 0xBF
                guard cont(i + 1, second), cont(i + 2) else { return nil }
                result.append(UInt32(b & 0x0F) << 12 | UInt32(bytes[i + 1] & 0x3F) << 6 | UInt32(bytes[i + 2] & 0x3F)); i += 3
            case 0xF0 ... 0xF4:
                let second: ClosedRange<UInt8> = b == 0xF0 ? 0x90 ... 0xBF : b == 0xF4 ? 0x80 ... 0x8F : 0x80 ... 0xBF
                guard cont(i + 1, second), cont(i + 2), cont(i + 3) else { return nil }
                result.append(UInt32(b & 0x07) << 18 | UInt32(bytes[i + 1] & 0x3F) << 12 | UInt32(bytes[i + 2] & 0x3F) << 6 | UInt32(bytes[i + 3] & 0x3F)); i += 4
            default:
                return nil
            }
        }
        return result
    }

    /// What `decodeText` must return for `bytes` (clauses 1.1, 1.2, 1.3, 1.5): binary wins over invalid UTF-8,
    /// invalid UTF-8 is refused, a leading U+FEFF is dropped, everything else is kept.
    static func expected(_ bytes: [UInt8]) -> Decoded {
        if bytes.prefix(8192).contains(0) { return .failure(.binary) }
        guard var scalars = scalars(bytes) else { return .failure(.notUTF8) }
        if scalars.first == 0xFEFF { scalars.removeFirst() }
        return .text(scalars)
    }
}

extension UTF8Oracle {
    /// What `decodeFile` must return for `bytes` (clause 1.5): as `expected`, but the leading mark is reported,
    /// and only the one leading mark is dropped (a second U+FEFF is text).
    static func expectedFile(_ bytes: [UInt8]) -> DecodedFile {
        switch expected(bytes) {
        case .failure(let failure): .failure(failure)
        case .text(let scalars): .file(scalars: scalars, hasByteOrderMark: bytes.starts(with: [0xEF, 0xBB, 0xBF]))
        }
    }
}
