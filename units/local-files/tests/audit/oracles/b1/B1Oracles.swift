import Foundation
import UniformTypeIdentifiers

// Slow, obviously correct references written from the clauses alone.

nonisolated enum B1Oracle {
    /// A file path as the clauses standardize it: `URL.standardizedFileURL.path`.
    static func standardized(_ path: String) -> String {
        URL(fileURLWithPath: path).standardizedFileURL.path
    }

    /// local-files#2.1: the folder is `/`, or the file's standardized path starts with the folder's path and `/`.
    static func isInside(file: String, folder: String) -> Bool {
        folder == "/" || standardized(file).hasPrefix(folder + "/")
    }

    /// local-files#1.5.
    static func mimeType(forPathExtension pathExtension: String) -> String {
        UTType(filenameExtension: pathExtension.lowercased())?.preferredMIMEType ?? "application/octet-stream"
    }

    /// local-files#1.1 for folders whose characters need only the usual path encoding.
    static func baseURL(forFolder folder: String) -> String {
        "localfile://file" + (folder.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? folder) + "/"
    }
}
