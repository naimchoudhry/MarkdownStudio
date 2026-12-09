// clear-implements: document-files#1.1
// clear-implements: document-files#1.2
// clear-implements: document-files#1.3
// clear-implements: document-files#1.4
// clear-implements: document-files#1.5
// clear-implements: document-files#2.1
// clear-implements: document-files#2.3
// clear-implements: document-files#2.4
// clear-implements: document-files#3.1
// clear-implements: document-files#3.3
import DocumentFilesContract
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    nonisolated static let markdownText = UTType(importedAs: DocumentContentTypes.markdownIdentifier, conformingTo: .plainText)
}

/// A text document: Markdown, or any other text file such as source code or a config file. The text is
/// read and written as UTF-8 exactly as it is, so a `.swift` or `.json` file stays what it was.
nonisolated public struct MarkdownDocument: TextFileDocument {
    /// `.data` lets files without a recognised type, such as `.zshrc`, open too, as long as they're text.
    public static let readableContentTypes: [UTType] = DocumentContentTypes.readableIdentifiers.map { identifier in
        contentType(identifier)
    }
    /// New documents are saved as Markdown or plain text; opened files are saved back as they were.
    public static let writableContentTypes: [UTType] = DocumentContentTypes.writableIdentifiers.map { identifier in
        contentType(identifier)
    }

    private static func contentType(_ identifier: String) -> UTType {
        identifier == DocumentContentTypes.markdownIdentifier ? .markdownText : UTType(identifier) ?? UTType(importedAs: identifier)
    }

    public var text: String
    /// Whether the file started with a byte order mark, so saving writes it back.
    public let hasByteOrderMark: Bool

    public init(text: String) {
        self.text = text
        hasByteOrderMark = false
    }

    public init() {
        text = ""
        hasByteOrderMark = false
    }

    public init(configuration: ReadConfiguration) throws {
        do {
            let decoded = try TextFileCoding.decode(configuration.file.regularFileContents)
            text = decoded.text
            hasByteOrderMark = decoded.hasByteOrderMark
        } catch {
            throw CocoaError(error.cocoaErrorCode)
        }
    }

    public func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: TextFileCoding.encode(text, byteOrderMark: hasByteOrderMark))
    }
}

/// How a file's bytes become a document's text, and back.
nonisolated enum TextFileCoding {
    private static let byteOrderMark = DocumentTextEncoding.byteOrderMark

    static func decode(_ data: Data?) throws(DocumentReadFailure) -> DecodedDocumentText {
        guard let data else { throw .noFileContents }
        // Only open text: refuse binary files rather than show (and risk saving) garbage.
        guard !data.prefix(DocumentTextEncoding.binaryProbeLength).contains(0) else { throw .binary }
        // A leading byte order mark isn't part of the text, but is remembered so saving puts it back. Only the
        // first one: a second U+FEFF after it is a character of the text.
        let hasByteOrderMark = data.starts(with: byteOrderMark)
        let bytes = hasByteOrderMark ? data.dropFirst(byteOrderMark.count) : data[...]
        guard let text = String(validating: bytes, as: UTF8.self) else { throw .notUTF8 }
        return DecodedDocumentText(text: text, hasByteOrderMark: hasByteOrderMark)
    }

    static func encode(_ text: String, byteOrderMark writesByteOrderMark: Bool) -> Data {
        writesByteOrderMark ? Data(byteOrderMark + Array(text.utf8)) : Data(text.utf8)
    }
}
