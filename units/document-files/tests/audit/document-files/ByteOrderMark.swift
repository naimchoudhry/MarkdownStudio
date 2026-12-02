import Testing
import Foundation
import DocumentFilesContract
import DocumentFiles

private let mark: [UInt8] = [0xEF, 0xBB, 0xBF]

// MARK: - 1.5 The mark is left out of the text and remembered

// clear-clause: document-files#1.5
@Test("document-files#1.5: the mark constant is EF BB BF")
func byteOrderMarkConstant() {
    #expect(DocumentTextEncoding.byteOrderMark == mark, "clause 1.5: expected EF BB BF, got \(hex(DocumentTextEncoding.byteOrderMark))")
}

// clear-clause: document-files#1.5
@Test("document-files#1.5: bytes EF BB BF 61 give text \"a\" with hasByteOrderMark true; decodeText gives \"a\" too")
func decodeFileMarkAndText() {
    let actual = decodeFile([0xEF, 0xBB, 0xBF, 0x61])
    #expect(actual == .file(scalars: [0x61], hasByteOrderMark: true), "clause 1.5: expected text a with mark true, got \(actual)")
    let plain = decode([0xEF, 0xBB, 0xBF, 0x61])
    #expect(plain == .text([0x61]), "clause 1.5: decodeText expected a, got \(plain)")
}

// clear-clause: document-files#1.5
@Test("document-files#1.5: bytes 61 give text \"a\" with hasByteOrderMark false")
func decodeFileNoMark() {
    let actual = decodeFile([0x61])
    #expect(actual == .file(scalars: [0x61], hasByteOrderMark: false), "clause 1.5: expected text a with mark false, got \(actual)")
}

// clear-clause: document-files#1.5
@Test("document-files#1.5: bytes EF BB BF give empty text with hasByteOrderMark true, and the file is not refused")
func decodeFileOnlyMark() {
    let actual = decodeFile(mark)
    #expect(actual == .file(scalars: [], hasByteOrderMark: true), "clause 1.5: expected empty text with mark true, got \(actual)")
    #expect(decodeFile(Data()) == .file(scalars: [], hasByteOrderMark: false), "clause 1.5: an empty file has no mark, got \(decodeFile(Data()))")
}

// clear-clause: document-files#1.5, document-files#1.1
@Test("document-files#1.5: bytes EF BB BF EF BB BF 61 give \"\\u{FEFF}a\" (the second mark is text) with the mark true")
func decodeFileSecondMarkIsText() {
    let bytes = mark + mark + [0x61]
    let actual = decodeFile(bytes)
    #expect(actual == .file(scalars: [0xFEFF, 0x61], hasByteOrderMark: true), "clause 1.5: expected U+FEFF, a with mark true, got \(actual)")
    #expect(decode(bytes) == .text([0xFEFF, 0x61]), "clause 1.5: decodeText expected U+FEFF, a, got \(decode(bytes))")
    // Three marks: only the first is the byte order mark.
    let three = decodeFile(mark + mark + mark)
    #expect(three == .file(scalars: [0xFEFF, 0xFEFF], hasByteOrderMark: true), "clause 1.5: expected two U+FEFF with mark true, got \(three)")
}

// clear-clause: document-files#1.5
@Test("document-files#1.5: must not show the mark in the text, and a mark that is not first is text, not a mark")
func decodeFileMarkNeverInText() {
    let leading = try? Unit.decodeFile(Data(mark + [0x78, 0x0D, 0x0A]))
    #expect(leading?.text == "x\r\n", "clause 1.5: expected text x CR LF, got \(String(describing: leading.map { scalarValues($0.text) }))")
    #expect(leading?.text.unicodeScalars.first?.value != 0xFEFF, "clause 1.5: the text must not show the mark")
    let middle = decodeFile([0x61] + mark + [0x62])
    #expect(middle == .file(scalars: [0x61, 0xFEFF, 0x62], hasByteOrderMark: false), "clause 1.5: a mark in the middle is text with mark false, got \(middle)")
}

// clear-clause: document-files#1.5, document-files#1.2, document-files#1.3, document-files#1.4
@Test("document-files#1.5: decodeFile fails as decodeText does (binary, not UTF-8, no contents), also behind a mark")
func decodeFileFailures() {
    #expect(decodeFile(nil) == .failure(.noFileContents), "clause 1.4: expected noFileContents, got \(decodeFile(nil))")
    #expect(decodeFile([0x61, 0x00]) == .failure(.binary), "clause 1.2: expected binary, got \(decodeFile([0x61, 0x00]))")
    #expect(decodeFile(mark + [0x61, 0x00]) == .failure(.binary), "clause 1.2: expected binary behind the mark, got \(decodeFile(mark + [0x61, 0x00]))")
    #expect(decodeFile([0x63, 0x61, 0x66, 0xE9]) == .failure(.notUTF8), "clause 1.3: expected notUTF8, got \(decodeFile([0x63, 0x61, 0x66, 0xE9]))")
    #expect(decodeFile(mark + [0x80]) == .failure(.notUTF8), "clause 1.3: expected notUTF8 behind the mark, got \(decodeFile(mark + [0x80]))")
    // A truncated mark is not a mark: it is not valid UTF-8.
    #expect(decodeFile([0xEF, 0xBB]) == .failure(.notUTF8), "clause 1.3: expected notUTF8 for a truncated mark, got \(decodeFile([0xEF, 0xBB]))")
}

// clear-clause: document-files#1.5, document-files#1.1
@Test("document-files#1.5: property: decodeFile agrees with the reference decoder, and decodeText gives the same text")
func decodeFileProperty() {
    var rng = AuditSeed.generator(salt: 15)
    for iteration in 0 ..< 400 {
        var bytes: [UInt8]
        switch iteration % 5 {
        case 0: bytes = utf8Bytes(TextGenerator.string(&rng, maxCount: 80))
        case 1: bytes = mark + utf8Bytes(TextGenerator.string(&rng, maxCount: 80))
        case 2: bytes = mark + mark + utf8Bytes(TextGenerator.string(&rng, maxCount: 80))
        case 3: bytes = mark + utf8Bytes("\u{FEFF}" + TextGenerator.string(&rng, maxCount: 40))
        default:
            bytes = (0 ..< Int.random(in: 0 ... 12, using: &rng)).map { _ in [0xEF, 0xBB, 0xBF, 0x61, 0x00, 0xC3, 0xA9].randomElement(using: &rng)! }
        }
        let actual = decodeFile(bytes)
        let expected = UTF8Oracle.expectedFile(bytes)
        #expect(actual == expected, "clause 1.5: iteration \(iteration), bytes \(hex(bytes)): expected \(expected), got \(actual). \(AuditSeed.note)")
        if case .file(let scalars, _) = expected {
            #expect(decode(bytes) == .text(scalars), "clause 1.5: iteration \(iteration): decodeText expected the same text, got \(decode(bytes)). \(AuditSeed.note)")
        }
    }
}

// MARK: - 2.1 / 2.4 Writing

// clear-clause: document-files#2.1
@Test("document-files#2.1: encodeText(\"a\\r\\nb\", byteOrderMark: false) is 61 0D 0A 62, the same as encodeText(\"a\\r\\nb\")")
func encodeWithoutMarkSameAsPlain() {
    let withFlag = [UInt8](Unit.encodeText("a\r\nb", byteOrderMark: false))
    #expect(withFlag == [0x61, 0x0D, 0x0A, 0x62], "clause 2.1: expected 61 0D 0A 62, got \(hex(withFlag))")
    #expect(withFlag == [UInt8](Unit.encodeText("a\r\nb")), "clause 2.1: expected the same bytes as encodeText(_:), got \(hex([UInt8](Unit.encodeText("a\r\nb"))))")
}

// clear-clause: document-files#2.1
@Test("document-files#2.1: property: without the mark nothing is added, and for text not starting with U+FEFF decodeText(encodeText(text)) == text")
func encodeWithoutMarkProperty() {
    var rng = AuditSeed.generator(salt: 211)
    for iteration in 0 ..< 300 {
        let text = TextGenerator.string(&rng, maxCount: iteration % 10 == 0 ? 3000 : 60)
        let flagged = [UInt8](Unit.encodeText(text, byteOrderMark: false))
        #expect(flagged == utf8Bytes(text), "clause 2.1: iteration \(iteration): expected \(hex(utf8Bytes(text))), got \(hex(flagged)). \(AuditSeed.note)")
        #expect(flagged == [UInt8](Unit.encodeText(text)), "clause 2.1: iteration \(iteration): encodeText(_:) differs from byteOrderMark: false. \(AuditSeed.note)")
        #expect(decode(Data(flagged)) == .text(scalarValues(text)), "clause 2.1: iteration \(iteration): round trip. \(AuditSeed.note)")
    }
}

// clear-clause: document-files#2.4
@Test("document-files#2.4: encodeText(\"a\", byteOrderMark: true) is EF BB BF 61; encodeText(\"\", byteOrderMark: true) is EF BB BF")
func encodeWithMarkExamples() {
    let a = [UInt8](Unit.encodeText("a", byteOrderMark: true))
    #expect(a == mark + [0x61], "clause 2.4: expected EF BB BF 61, got \(hex(a))")
    let empty = [UInt8](Unit.encodeText("", byteOrderMark: true))
    #expect(empty == mark, "clause 2.4: expected EF BB BF, got \(hex(empty))")
}

// clear-clause: document-files#2.4, document-files#2.1
@Test("document-files#2.4: a file EF BB BF 61 opened, \"b\" typed at the end, saved gives EF BB BF 61 62")
func markedFileEditedAndSaved() throws {
    let opened = try Unit.decodeFile(Data(mark + [0x61]))
    let saved = [UInt8](Unit.encodeText(opened.text + "b", byteOrderMark: opened.hasByteOrderMark))
    #expect(saved == mark + [0x61, 0x62], "clause 2.4: expected EF BB BF 61 62, got \(hex(saved))")
}

// clear-clause: document-files#2.4, document-files#2.1
@Test("document-files#2.4: a file 61 opened and saved gives 61; a new document \"x\" gives 78 (no mark gained)")
func unmarkedFilesGainNoMark() throws {
    let opened = try Unit.decodeFile(Data([0x61]))
    #expect(!opened.hasByteOrderMark, "clause 2.4: a file without the mark must not report one")
    let saved = [UInt8](Unit.encodeText(opened.text, byteOrderMark: opened.hasByteOrderMark))
    #expect(saved == [0x61], "clause 2.4: expected 61, got \(hex(saved))")
    let document = Unit.Document(text: "x")
    #expect(!document.hasByteOrderMark, "clause 2.4: a new document must have hasByteOrderMark false")
    let fresh = [UInt8](Unit.encodeText(document.text, byteOrderMark: document.hasByteOrderMark))
    #expect(fresh == [0x78], "clause 2.4: a new document expected 78, got \(hex(fresh))")
}

// clear-clause: document-files#2.4
@Test("document-files#2.4: must not write the mark twice or drop it: text starting with U+FEFF and the mark gives two marks, read back as one mark and one text U+FEFF")
func markNotWrittenTwice() throws {
    let once = [UInt8](Unit.encodeText("x", byteOrderMark: true))
    #expect(once.starts(with: mark) && !once.dropFirst(3).starts(with: mark), "clause 2.4: expected one mark, got \(hex(once))")
    let twice = [UInt8](Unit.encodeText("\u{FEFF}x", byteOrderMark: true))
    #expect(twice == mark + mark + [0x78], "clause 2.4: expected EF BB BF EF BB BF 78, got \(hex(twice))")
    let back = try Unit.decodeFile(Data(twice))
    #expect(scalarValues(back.text) == [0xFEFF, 0x78] && back.hasByteOrderMark, "clause 2.4: expected U+FEFF, x with mark, got \(scalarValues(back.text)) \(back.hasByteOrderMark)")
}

// clear-clause: document-files#2.4, document-files#2.1
@Test("document-files#2.4: property: for any bytes decodeFile accepts, encodeText(r.text, byteOrderMark: r.hasByteOrderMark) == bytes")
func byteRoundTripProperty() {
    var rng = AuditSeed.generator(salt: 24)
    var accepted = 0
    for iteration in 0 ..< 500 {
        var bytes: [UInt8]
        switch iteration % 5 {
        case 0: bytes = utf8Bytes(TextGenerator.string(&rng, maxCount: 80))
        case 1: bytes = mark + utf8Bytes(TextGenerator.string(&rng, maxCount: 80))
        case 2: bytes = mark + mark + utf8Bytes(TextGenerator.string(&rng, maxCount: 80))
        case 3: bytes = utf8Bytes("\u{FEFF}" + TextGenerator.string(&rng, maxCount: 40))
        default:
            bytes = (0 ..< Int.random(in: 0 ... 12, using: &rng)).map { _ in [0xEF, 0xBB, 0xBF, 0x61, 0x00, 0xC3, 0xA9, 0x80].randomElement(using: &rng)! }
        }
        guard let result = try? Unit.decodeFile(Data(bytes)) else { continue }
        accepted += 1
        let again = [UInt8](Unit.encodeText(result.text, byteOrderMark: result.hasByteOrderMark))
        #expect(again == bytes, "clause 2.4: iteration \(iteration): expected \(hex(bytes)) back, got \(hex(again)). \(AuditSeed.note)")
    }
    #expect(accepted > 100, "clause 2.4: the generator should produce many accepted inputs, got \(accepted). \(AuditSeed.note)")
}

// clear-clause: document-files#2.4, document-files#1.5
@Test("document-files#2.4: property: text and flag survive encode then decode (flag true or false)")
func textRoundTripProperty() {
    var rng = AuditSeed.generator(salt: 241)
    for iteration in 0 ..< 300 {
        let text = Bool.random(using: &rng) ? "\u{FEFF}" + TextGenerator.string(&rng, maxCount: 40) : TextGenerator.string(&rng, maxCount: 60)
        let flag = Bool.random(using: &rng)
        let bytes = Unit.encodeText(text, byteOrderMark: flag)
        let back = decodeFile(bytes)
        // Without the mark, text starting with U+FEFF reads back as mark + the rest (2.1's exception).
        let expected: DecodedFile = !flag && text.unicodeScalars.first?.value == 0xFEFF
            ? .file(scalars: scalarValues(String(text.unicodeScalars.dropFirst())), hasByteOrderMark: true)
            : .file(scalars: scalarValues(text), hasByteOrderMark: flag)
        #expect(back == expected, "clause 2.4: iteration \(iteration): text \(scalarValues(text).prefix(6)), flag \(flag): expected \(expected), got \(back). \(AuditSeed.note)")
    }
}

// clear-clause: document-files#2.4, document-files#1.5
@Test("document-files#2.4: opening a file with the mark, editing and saving it writes the mark back", .disabled("BACKLOG: needs a UI scenario test"))
func documentSavesMarkBack() {
    // Tier 2 BACKLOG, reason: the clause is about the document the app's DocumentGroup reads and writes.
    // `ReadConfiguration` and `WriteConfiguration` can't be constructed by a test, and `TextFileDocument` has no
    // way to be made from bytes, so `hasByteOrderMark` of a document read from a file can't be set up. The model-level
    // evidence is above (decodeFile, encodeText(_:byteOrderMark:), the byte round-trip property, and a new
    // document's hasByteOrderMark being false). Scenario: open a file EF BB BF 61, type b at the end, ⌘S: the file
    // is EF BB BF 61 62; open a file 61 and save: 61. Recorded as a contract gap.
}
