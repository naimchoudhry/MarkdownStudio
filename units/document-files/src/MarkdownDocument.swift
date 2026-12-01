// clear-implements: document-files#1.1, document-files#1.2, document-files#1.3, document-files#1.4, document-files#1.5, document-files#2.1, document-files#2.2, document-files#2.3, document-files#3.1, document-files#3.3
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

    public init(text: String) {
        self.text = text
    }

    public init() {
        text = ""
    }

    public init(configuration: ReadConfiguration) throws {
        do {
            text = try TextFileCoding.decode(configuration.file.regularFileContents)
        } catch {
            throw CocoaError(error.cocoaErrorCode)
        }
    }

    public func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: TextFileCoding.encode(text))
    }
}

/// How a file's bytes become a document's text, and back.
nonisolated enum TextFileCoding {
    private static let byteOrderMark: [UInt8] = [0xEF, 0xBB, 0xBF]

    static func decode(_ data: Data?) throws(DocumentReadFailure) -> String {
        guard let data else { throw .noFileContents }
        // Only open text: refuse binary files rather than show (and risk saving) garbage.
        guard !data.prefix(DocumentTextEncoding.binaryProbeLength).contains(0) else { throw .binary }
        // A leading byte order mark isn't part of the text.
        let bytes = data.starts(with: byteOrderMark) ? data.dropFirst(byteOrderMark.count) : data[...]
        guard let text = String(validating: bytes, as: UTF8.self) else { throw .notUTF8 }
        return text
    }

    static func encode(_ text: String) -> Data {
        Data(text.utf8)
    }
}
