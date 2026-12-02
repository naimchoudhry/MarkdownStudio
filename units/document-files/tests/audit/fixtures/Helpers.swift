import Foundation
import DocumentFilesContract
import DocumentFiles

typealias Unit = DocumentFilesUnit

/// The outcome of decoding, comparable: text as its Unicode scalars (String == would hide normalisation).
enum Decoded: Equatable, CustomStringConvertible {
    case text([UInt32])
    case failure(DocumentReadFailure)

    var description: String {
        switch self {
        case .text(let scalars): "text(\(scalars.count) scalars \(scalars.prefix(12).map { String($0, radix: 16) }))"
        case .failure(let failure): "\(failure)"
        }
    }
}

func scalarValues(_ text: String) -> [UInt32] { text.unicodeScalars.map(\.value) }

func decode(_ data: Data?) -> Decoded {
    do {
        let text = try Unit.decodeText(data)
        return .text(scalarValues(text))
    } catch {
        return .failure(error)
    }
}

func decode(_ bytes: [UInt8]) -> Decoded { decode(Data(bytes)) }

func utf8Bytes(_ text: String) -> [UInt8] { Array(text.utf8) }

func hex(_ bytes: [UInt8]) -> String { bytes.prefix(16).map { String($0, radix: 16) }.joined(separator: " ") }

/// A fresh directory in the temporary directory, removed by the caller.
func makeTemporaryDirectory() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent("DocumentFilesAudit-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

func fileURL(_ path: String) -> URL { URL(fileURLWithPath: path) }

/// The outcome of `decodeFile`: the text as scalars, the byte order mark flag, or the failure.
enum DecodedFile: Equatable, CustomStringConvertible {
    case file(scalars: [UInt32], hasByteOrderMark: Bool)
    case failure(DocumentReadFailure)

    var description: String {
        switch self {
        case .file(let scalars, let mark): "file(\(scalars.count) scalars \(scalars.prefix(12).map { String($0, radix: 16) }), mark \(mark))"
        case .failure(let failure): "\(failure)"
        }
    }
}

func decodeFile(_ data: Data?) -> DecodedFile {
    do {
        let result = try Unit.decodeFile(data)
        return .file(scalars: scalarValues(result.text), hasByteOrderMark: result.hasByteOrderMark)
    } catch {
        return .failure(error)
    }
}

func decodeFile(_ bytes: [UInt8]) -> DecodedFile { decodeFile(Data(bytes)) }
