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

    /// local-files#2.1 (REV-2): the path with each symbolic link replaced by where it leads and each `..` applied
    /// after that, as far as the enclosing folders exist; a name that doesn't exist is kept as written. Walks the
    /// path one name at a time with `realpath(3)`.
    static func realPath(_ path: String) -> String {
        var current = "/"
        for part in path.split(separator: "/", omittingEmptySubsequences: true) {
            switch part {
            case ".": continue
            case "..":
                current = (current as NSString).deletingLastPathComponent
                if current.isEmpty { current = "/" }
            default:
                let next = current == "/" ? "/" + part : current + "/" + part
                current = existingRealPath(next) ?? next
            }
        }
        return current
    }

    /// `realpath(3)` of a path that exists, else nil.
    static func existingRealPath(_ path: String) -> String? {
        guard let resolved = realpath(path, nil) else { return nil }
        defer { free(resolved) }
        return String(cString: resolved)
    }

    /// local-files#2.1 (REV-2): the folder is `/`, or the file's real path starts with the folder's real path and `/`.
    static func isInsideReal(file: String, folder: String) -> Bool {
        folder == "/" || realPath(file).hasPrefix(realPath(folder) + "/")
    }
}
