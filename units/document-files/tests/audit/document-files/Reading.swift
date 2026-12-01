import Testing
import Foundation
import DocumentFilesContract
import DocumentFiles

// MARK: - 1.1 Decoding keeps every character

// clear-clause: document-files#1.1
@Test("document-files#1.1: bytes 61 0D 0A 62 give \"a\\r\\nb\" (CR LF kept)")
func decodeKeepsCRLF() {
    let actual = decode([0x61, 0x0D, 0x0A, 0x62])
    #expect(actual == .text([0x61, 0x0D, 0x0A, 0x62]), "clause 1.1: expected a CR LF b, got \(actual)")
}

// clear-clause: document-files#1.1
@Test("document-files#1.1: decomposed é, emoji and the final newline are kept as the same scalars")
func decodeKeepsDecomposedScalars() {
    let text = "cafe\u{301} 🎉\n"
    let expected = scalarValues(text)
    #expect(expected == [0x63, 0x61, 0x66, 0x65, 0x301, 0x20, 0x1F389, 0x0A])
    let actual = decode(utf8Bytes(text))
    #expect(actual == .text(expected), "clause 1.1: expected \(expected), got \(actual)")
    // Composed é stays composed, decomposed stays decomposed: no normalisation either way.
    #expect(decode([0xC3, 0xA9]) == .text([0xE9]), "clause 1.1: composed é must stay one scalar, got \(decode([0xC3, 0xA9]))")
    #expect(decode([0x65, 0xCC, 0x81]) == .text([0x65, 0x301]), "clause 1.1: decomposed é must stay two scalars, got \(decode([0x65, 0xCC, 0x81]))")
}

// clear-clause: document-files#1.1
@Test("document-files#1.1: an empty file (0 bytes) opens as the empty text")
func decodeEmptyFile() {
    let actual = decode(Data())
    #expect(actual == .text([]), "clause 1.1: expected empty text, got \(actual)")
}

// clear-clause: document-files#1.1
@Test("document-files#1.1: line endings, whitespace and the final newline are never changed")
func decodeChangesNothing() {
    let samples = [
        "a\rb", "a\nb", "a\r\nb\r\n", "\n\n\n", "   leading", "trailing \t ", "\u{A0}nbsp\u{A0}", "x\n", "x", "x\n\n",
        "\u{2028}line sep\u{2029}", "mid\u{FEFF}dle", "\r", "\r\n", "tab\tseparated\t",
    ]
    for sample in samples {
        let actual = decode(utf8Bytes(sample))
        #expect(actual == .text(scalarValues(sample)), "clause 1.1: expected \(scalarValues(sample)) for \(sample.debugDescription), got \(actual)")
    }
}

// clear-clause: document-files#1.1
@Test("document-files#1.1: property: any valid UTF-8 text without NUL decodes to exactly its scalars")
func decodeProperty() {
    var rng = AuditSeed.generator(salt: 11)
    for iteration in 0 ..< 300 {
        let text = TextGenerator.string(&rng, maxCount: iteration % 10 == 0 ? 5000 : 60)
        let bytes = utf8Bytes(text)
        let actual = decode(bytes)
        #expect(actual == .text(scalarValues(text)), "clause 1.1: iteration \(iteration), bytes \(hex(bytes)), expected the text's scalars, got \(actual). \(AuditSeed.note)")
    }
}

// MARK: - 1.2 Binary files

// clear-clause: document-files#1.2
@Test("document-files#1.2: a PNG header is refused as binary")
func decodePNGHeader() {
    let actual = decode([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D])
    #expect(actual == .failure(.binary), "clause 1.2: expected binary, got \(actual)")
}

// clear-clause: document-files#1.2
@Test("document-files#1.2: UTF-16LE \"ab\" (61 00 62 00) is refused as binary")
func decodeUTF16() {
    let actual = decode([0x61, 0x00, 0x62, 0x00])
    #expect(actual == .failure(.binary), "clause 1.2: expected binary, got \(actual)")
}

// clear-clause: document-files#1.2
@Test("document-files#1.2: 8,192 bytes of 61 then 00: the NUL is past the probe, so it decodes with a U+0000")
func decodeNulJustPastProbe() {
    #expect(DocumentTextEncoding.binaryProbeLength == 8192, "clause 1.2: expected probe length 8192, got \(DocumentTextEncoding.binaryProbeLength)")
    let bytes = [UInt8](repeating: 0x61, count: 8192) + [0x00]
    let expected = [UInt32](repeating: 0x61, count: 8192) + [0x00]
    let actual = decode(bytes)
    #expect(actual == .text(expected), "clause 1.2: expected 8192 a and one U+0000, got \(actual)")
}

// clear-clause: document-files#1.2
@Test("document-files#1.2: boundary: a NUL at byte index 8191 is binary, at 8192 it is not")
func decodeProbeBoundary() {
    for index in [0, 1, 8190, 8191] {
        var bytes = [UInt8](repeating: 0x61, count: 9000)
        bytes[index] = 0
        let actual = decode(bytes)
        #expect(actual == .failure(.binary), "clause 1.2: NUL at index \(index) inside the probe: expected binary, got \(actual)")
    }
    for index in [8192, 8193, 8999] {
        var bytes = [UInt8](repeating: 0x61, count: 9000)
        bytes[index] = 0
        var expected = [UInt32](repeating: 0x61, count: 9000)
        expected[index] = 0
        let actual = decode(bytes)
        #expect(actual == .text(expected), "clause 1.2: NUL at index \(index) past the probe: expected text, got \(actual)")
    }
    #expect(decode([0x00]) == .failure(.binary), "clause 1.2: a single NUL byte is binary, got \(decode([0x00]))")
}

// clear-clause: document-files#1.2
@Test("document-files#1.2: a NUL in the probe makes a file binary even when it is also not UTF-8")
func decodeBinaryBeatsNotUTF8() {
    #expect(decode([0xFF, 0x00]) == .failure(.binary), "clause 1.2: expected binary, got \(decode([0xFF, 0x00]))")
    #expect(decode([0x80, 0x61, 0x00]) == .failure(.binary), "clause 1.2: expected binary, got \(decode([0x80, 0x61, 0x00]))")
}

// clear-clause: document-files#1.2
@Test("document-files#1.2: property: a NUL inserted in valid text is binary exactly when it is in the first 8,192 bytes")
func decodeNulInsertedProperty() {
    var rng = AuditSeed.generator(salt: 12)
    for iteration in 0 ..< 200 {
        let text = TextGenerator.string(&rng, maxCount: iteration % 2 == 0 ? 6000 : 80)
        var bytes = utf8Bytes(text)
        // Insert at a scalar boundary so the rest stays valid UTF-8.
        let scalars = Array(text.unicodeScalars)
        let cut = Int.random(in: 0 ... scalars.count, using: &rng)
        let head = utf8Bytes(String(String.UnicodeScalarView(scalars[0 ..< cut])))
        bytes = head + [0x00] + utf8Bytes(String(String.UnicodeScalarView(scalars[cut...])))
        if scalars.first?.value == 0xFEFF { continue }
        let actual = decode(bytes)
        let expected: Decoded = head.count < 8192 ? .failure(.binary) : UTF8Oracle.expected(bytes)
        #expect(actual == expected, "clause 1.2: iteration \(iteration), NUL at byte \(head.count): expected \(expected), got \(actual). \(AuditSeed.note)")
    }
}

// MARK: - 1.3 Not UTF-8

// clear-clause: document-files#1.3
@Test("document-files#1.3: Latin-1 \"café\" (63 61 66 E9) is refused as not UTF-8")
func decodeLatin1() {
    let actual = decode([0x63, 0x61, 0x66, 0xE9])
    #expect(actual == .failure(.notUTF8), "clause 1.3: expected notUTF8, got \(actual)")
}

// clear-clause: document-files#1.3
@Test("document-files#1.3: a lone continuation byte 80 is refused as not UTF-8")
func decodeLoneContinuation() {
    let actual = decode([0x80])
    #expect(actual == .failure(.notUTF8), "clause 1.3: expected notUTF8, got \(actual)")
}

// clear-clause: document-files#1.3
@Test("document-files#1.3: other encodings are not guessed (Mac Roman, UTF-16 BOM, overlong, surrogate, truncated, out of range)")
func decodeOtherEncodingsRefused() {
    let invalid: [(String, [UInt8])] = [
        ("Mac Roman é (8E)", [0x63, 0x61, 0x66, 0x8E]),
        ("UTF-16 BOM only (FF FE)", [0xFF, 0xFE]),
        ("UTF-16 BE BOM (FE FF)", [0xFE, 0xFF]),
        ("overlong slash (C0 AF)", [0xC0, 0xAF]),
        ("overlong E0 80 80", [0xE0, 0x80, 0x80]),
        ("encoded surrogate ED A0 80", [0xED, 0xA0, 0x80]),
        ("above U+10FFFF (F4 90 80 80)", [0xF4, 0x90, 0x80, 0x80]),
        ("F5 lead byte", [0xF5, 0x80, 0x80, 0x80]),
        ("truncated three-byte sequence (E2 82)", [0xE2, 0x82]),
        ("truncated four-byte sequence at end (61 F0 9F 8E)", [0x61, 0xF0, 0x9F, 0x8E]),
        ("lead byte then ASCII (C3 28)", [0xC3, 0x28]),
        ("FF", [0xFF]),
    ]
    for (label, bytes) in invalid {
        let actual = decode(bytes)
        #expect(actual == .failure(.notUTF8), "clause 1.3: \(label): expected notUTF8, got \(actual)")
    }
}

// clear-clause: document-files#1.3
@Test("document-files#1.3: invalid UTF-8 whose NUL is past the probe is notUTF8, not binary")
func decodeInvalidWithLateNul() {
    let bytes = [UInt8](repeating: 0x61, count: 8192) + [0x00, 0xFF]
    let actual = decode(bytes)
    #expect(actual == .failure(.notUTF8), "clause 1.3: expected notUTF8, got \(actual)")
}

// clear-clause: document-files#1.1, document-files#1.2, document-files#1.3, document-files#1.5
@Test("document-files#1.3: fuzz: random and mutated bytes never crash and always agree with the reference decoder")
func decodeFuzz() {
    var rng = AuditSeed.generator(salt: 13)
    for iteration in 0 ..< 600 {
        var bytes: [UInt8]
        switch iteration % 4 {
        case 0:
            bytes = (0 ..< Int.random(in: 0 ... 64, using: &rng)).map { _ in UInt8.random(in: 0 ... 255, using: &rng) }
        case 1:
            bytes = utf8Bytes(TextGenerator.string(&rng, maxCount: 200))
            for _ in 0 ..< Int.random(in: 0 ... 3, using: &rng) where !bytes.isEmpty {
                bytes[Int.random(in: 0 ..< bytes.count, using: &rng)] = UInt8.random(in: 0 ... 255, using: &rng)
            }
        case 2:
            bytes = utf8Bytes(TextGenerator.string(&rng, maxCount: 200))
            bytes.insert(contentsOf: [0xEF, 0xBB, 0xBF], at: 0)
        default:
            bytes = [UInt8](repeating: 0x62, count: Int.random(in: 8185 ... 8200, using: &rng))
            bytes.append(contentsOf: [0x00, 0xC3, 0xA9])
        }
        let actual = decode(bytes)
        let expected = UTF8Oracle.expected(bytes)
        #expect(actual == expected, "clauses 1.1-1.5: iteration \(iteration), \(bytes.count) bytes starting \(hex(bytes)): expected \(expected), got \(actual). \(AuditSeed.note)")
    }
}

// MARK: - 1.4 No file contents

// clear-clause: document-files#1.4
@Test("document-files#1.4: decodeText(nil) throws noFileContents")
func decodeNil() {
    let actual = decode(nil)
    #expect(actual == .failure(.noFileContents), "clause 1.4: expected noFileContents, got \(actual)")
    // Must not open an empty document in its place: nil is not the same as an empty file.
    #expect(decode(nil) != decode(Data()), "clause 1.4: nil data must not decode like an empty file")
}

// clear-clause: document-files#1.4, document-files#1.2, document-files#1.3
@Test("document-files#1.4: the failures are reported as the stated Cocoa errors")
func failureCocoaCodes() {
    #expect(DocumentReadFailure.noFileContents.cocoaErrorCode == .fileReadCorruptFile, "clause 1.4: expected fileReadCorruptFile, got \(DocumentReadFailure.noFileContents.cocoaErrorCode)")
    #expect(DocumentReadFailure.binary.cocoaErrorCode == .fileReadInapplicableStringEncoding, "clause 1.2: expected fileReadInapplicableStringEncoding, got \(DocumentReadFailure.binary.cocoaErrorCode)")
    #expect(DocumentReadFailure.notUTF8.cocoaErrorCode == .fileReadInapplicableStringEncoding, "clause 1.3: expected fileReadInapplicableStringEncoding, got \(DocumentReadFailure.notUTF8.cocoaErrorCode)")
}

// MARK: - 1.5 Byte order mark

// clear-clause: document-files#1.5
@Test("document-files#1.5: bytes EF BB BF 61 give \"a\" (the mark is dropped)")
func decodeBOMDropped() {
    let actual = decode([0xEF, 0xBB, 0xBF, 0x61])
    #expect(actual == .text([0x61]), "clause 1.5: expected [a], got \(actual)")
}

// clear-clause: document-files#1.5
@Test("document-files#1.5: a file of just the mark opens (empty text), and a mark that is not first is kept")
func decodeBOMEdges() {
    #expect(decode([0xEF, 0xBB, 0xBF]) == .text([]), "clause 1.5: a lone BOM must open as empty text, got \(decode([0xEF, 0xBB, 0xBF]))")
    #expect(decode([0x61, 0xEF, 0xBB, 0xBF, 0x62]) == .text([0x61, 0xFEFF, 0x62]), "clause 1.5: a BOM in the middle is ordinary text, got \(decode([0x61, 0xEF, 0xBB, 0xBF, 0x62]))")
    #expect(decode([0xEF, 0xBB, 0xBF, 0x0D, 0x0A]) == .text([0x0D, 0x0A]), "clause 1.5: text after the mark is untouched, got \(decode([0xEF, 0xBB, 0xBF, 0x0D, 0x0A]))")
}

// MARK: - Reading a real file

// clear-clause: document-files#1.1, document-files#1.2, document-files#1.3
@Test("document-files#1.1: bytes read back from a temporary file decode as the same text")
func decodeFromTemporaryFile() throws {
    let directory = try makeTemporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("notes.md")
    let text = "# Title\r\n\r\ncafe\u{301} 🎉\r\n"
    try Data(utf8Bytes(text)).write(to: url)
    let data = try Data(contentsOf: url)
    #expect(decode(data) == .text(scalarValues(text)), "clause 1.1: expected the file's scalars, got \(decode(data))")
    try Data([0x89, 0x50, 0x00]).write(to: url)
    #expect(decode(try Data(contentsOf: url)) == .failure(.binary), "clause 1.2: expected binary for a file with a NUL")
}
