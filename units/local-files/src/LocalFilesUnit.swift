// clear-implements: local-files#1.5
// clear-implements: local-files#2.6
// clear-implements: local-files#2.7
import Foundation
import UniformTypeIdentifiers
import LocalFilesContract

/// Local files next to a document: the app-wide folder access and the file server for the rendered pane.
public enum LocalFilesUnit: LocalFilesEntryPoint {
    public static func makeFolderAccess(defaults: UserDefaults, bookmarks: any SecurityScopedBookmarking,
                                        chooser: any FolderChoosing) -> any FolderAccessing {
        FolderAccess(defaults: defaults, bookmarks: bookmarks, chooser: chooser)
    }

    public static func makeSystemBookmarks() -> any SecurityScopedBookmarking {
        SystemBookmarks()
    }

    public static func makeOpenPanelChooser() -> any FolderChoosing {
        OpenPanelFolderChooser()
    }

    public static func makeFileServer(access: any FolderAccessing,
                                      readFile: @escaping (URL) throws -> Data) -> any LocalFileServing {
        LocalFileServer(access: access, readFile: readFile)
    }

    public static func mimeType(forPathExtension pathExtension: String) -> String {
        UTType(filenameExtension: pathExtension.lowercased())?.preferredMIMEType ?? "application/octet-stream"
    }
}
