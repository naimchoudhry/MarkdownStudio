import Testing
import Foundation
import UniformTypeIdentifiers
import DocumentFilesContract
import DocumentFiles

// MARK: - 2.1 Writing exact UTF-8

// clear-clause: document-files#2.1
@Test("document-files#2.1: \"a\\r\\nb\" is saved as bytes 61 0D 0A 62")
func encodeCRLF() {
    let actual = [UInt8](Unit.encodeText("a\r\nb"))
    #expect(actual == [0x61, 0x0D, 0x0A, 0x62], "clause 2.1: expected 61 0D 0A 62, got \(hex(actual))")
}

// clear-clause: document-files#2.1
@Test("document-files#2.1: the empty text is saved as 0 bytes")
func encodeEmpty() {
    let actual = Unit.encodeText("")
    #expect(actual.count == 0, "clause 2.1: expected 0 bytes, got \(actual.count)")
}

// clear-clause: document-files#2.1
@Test("document-files#2.1: nothing is added: no byte order mark, no line ending change, no final newline")
func encodeAddsNothing() {
    let samples = ["a", "a\n", "a\n\n", "a\r", "a\rb\nc\r\nd", "  x  ", "cafe\u{301}", "\u{E9}", "🎉", "\t"]
    for sample in samples {
        let actual = [UInt8](Unit.encodeText(sample))
        #expect(actual == utf8Bytes(sample), "clause 2.1: \(sample.debugDescription): expected \(hex(utf8Bytes(sample))), got \(hex(actual))")
        #expect(!(actual.starts(with: [0xEF, 0xBB, 0xBF])), "clause 2.1: a byte order mark was added to \(sample.debugDescription)")
    }
}

// clear-clause: document-files#2.1
@Test("document-files#2.1: text that starts with U+FEFF is written as it is, without a second mark or a removal")
func encodeLeadingFEFF() {
    let actual = [UInt8](Unit.encodeText("\u{FEFF}x"))
    #expect(actual == [0xEF, 0xBB, 0xBF, 0x78], "clause 2.1: expected EF BB BF 78, got \(hex(actual))")
}

// clear-clause: document-files#2.1
@Test("document-files#2.1: property: encodeText is the text's UTF-8 and decodeText(encodeText(text)) == text")
func encodeRoundTripProperty() {
    var rng = AuditSeed.generator(salt: 21)
    for iteration in 0 ..< 300 {
        let text = TextGenerator.string(&rng, maxCount: iteration % 10 == 0 ? 5000 : 60)
        let encoded = [UInt8](Unit.encodeText(text))
        #expect(encoded == utf8Bytes(text), "clause 2.1: iteration \(iteration): expected \(hex(utf8Bytes(text))), got \(hex(encoded)). \(AuditSeed.note)")
        let decoded = decode(Data(encoded))
        #expect(decoded == .text(scalarValues(text)), "clause 2.1: iteration \(iteration): round trip expected the same scalars, got \(decoded). \(AuditSeed.note)")
    }
}

// clear-clause: document-files#2.1
@Test("document-files#2.1: the document keeps the text it is given (TextFileDocument)")
func documentKeepsText() {
    let text = "a\r\nb\u{301}\n"
    var document = Unit.Document(text: text)
    #expect(scalarValues(document.text) == scalarValues(text), "clause 2.1: expected the given text, got \(scalarValues(document.text))")
    document.text = "changed"
    #expect(document.text == "changed", "clause 2.1: expected the new text, got \(document.text)")
}

// clear-clause: document-files#2.1
@Test("document-files#2.1: bytes written to a temporary file are exactly the encoded text")
func encodeWritesToFile() throws {
    let directory = try makeTemporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent("out.txt")
    let text = "line one\r\nline two\n  \u{301}end"
    try Unit.encodeText(text).write(to: url)
    let onDisk = [UInt8](try Data(contentsOf: url))
    #expect(onDisk == utf8Bytes(text), "clause 2.1: expected \(hex(utf8Bytes(text))), got \(hex(onDisk))")
}

// MARK: - 2.2 Saving back to the same file

// clear-clause: document-files#2.2
@Test("document-files#2.2: a document opened from script.swift saves back to script.swift, still Swift source", .disabled("BACKLOG: needs a UI scenario test"))
func saveKeepsNameAndType() {
    // Tier 2 BACKLOG, reason: the clause is about what the document system (NSDocument / DocumentGroup) writes.
    // The contract exposes `FileDocument.fileWrapper(configuration:)` but `ReadConfiguration` and
    // `WriteConfiguration` can't be constructed by a test, so name and content type of a saved file can't be
    // observed through the contract. Scenario: open script.swift, edit, ⌘S; the file is still script.swift,
    // contents type still Swift source, no .md or .txt appears. Recorded as a contract gap.
}

// MARK: - 2.3 First save of a new document

// clear-clause: document-files#2.3
@Test("document-files#2.3: a new document offers Markdown then Plain Text, in that order")
func writableTypes() {
    #expect(DocumentContentTypes.writableIdentifiers == ["net.daringfireball.markdown", "public.plain-text"], "clause 2.3: expected [markdown, plain-text], got \(DocumentContentTypes.writableIdentifiers)")
    let actual = Unit.Document.writableContentTypes.map(\.identifier)
    #expect(actual == ["net.daringfireball.markdown", "public.plain-text"], "clause 2.3: the document's writableContentTypes: expected [markdown, plain-text], got \(actual)")
}

// clear-clause: document-files#2.3
@Test("document-files#2.3: no other type is offered for a new document")
func writableTypesOnlyTwo() {
    let actual = Unit.Document.writableContentTypes.map(\.identifier)
    #expect(actual.count == 2, "clause 2.3: expected exactly 2 writable types, got \(actual)")
    for other in ["public.text", "public.source-code", "public.json", "public.data", "public.html", "public.xml", "public.script"] {
        #expect(!actual.contains(other), "clause 2.3: \(other) must not be offered for a new document, got \(actual)")
    }
}

// clear-clause: document-files#2.3
@Test("document-files#2.3: a new document saved as \"Notes\" with the default type gets the extension .md")
func defaultTypeExtension() {
    let defaultType = Unit.Document.writableContentTypes.first
    #expect(defaultType?.identifier == "net.daringfireball.markdown", "clause 2.3: expected the default type to be Markdown, got \(String(describing: defaultType?.identifier))")
    #expect(DocumentContentTypes.markdownExtensions.first == "md", "clause 2.3: expected the first Markdown extension md, got \(String(describing: DocumentContentTypes.markdownExtensions.first))")
    #expect(defaultType?.preferredFilenameExtension == "md", "clause 2.3: expected Notes.md, got extension \(String(describing: defaultType?.preferredFilenameExtension))")
}
