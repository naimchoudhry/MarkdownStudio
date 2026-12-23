// clear-implements: document-files#1.1
// clear-implements: document-files#1.5
// clear-implements: document-files#2.1
// clear-implements: document-files#2.4
// clear-implements: document-files#3.1
// clear-implements: document-files#4.2
// clear-implements: document-files#4.7
// clear-implements: document-files#4.8
// clear-implements: document-files#5.1
// clear-implements: document-files#7.2
import DocumentFilesContract
import SwiftUI
import UniformTypeIdentifiers

public enum DocumentFilesUnit: DocumentFilesEntryPoint {
    public typealias Document = MarkdownDocument

    public static func decodeText(_ data: Data?) throws(DocumentReadFailure) -> String {
        try TextFileCoding.decode(data).text
    }

    public static func encodeText(_ text: String) -> Data {
        TextFileCoding.encode(text, byteOrderMark: false)
    }

    public static func decodeFile(_ data: Data?) throws(DocumentReadFailure) -> DecodedDocumentText {
        try TextFileCoding.decode(data)
    }

    public static func encodeText(_ text: String, byteOrderMark: Bool) -> Data {
        TextFileCoding.encode(text, byteOrderMark: byteOrderMark)
    }

    public static var readableContentTypes: [UTType] { MarkdownDocument.readableContentTypes }

    public static func format(for url: URL?, text: String) -> DocumentFormat {
        DocumentFormats.format(for: url, text: text)
    }

    public static func makeRevertModel(host: any DocumentRevertHost) -> any DocumentRevertModel {
        DocumentRevert(host: host)
    }

    public static func makeRevertMenu(model: any DocumentRevertModel, text: String) -> AnyView {
        AnyView(RevertMenu(revert: model, text: text))
    }
}
