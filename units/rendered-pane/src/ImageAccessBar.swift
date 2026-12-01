// clear-implements: local-files#3.1, local-files#3.2, local-files#3.3
import SwiftUI
import LocalFilesContract

/// Shown above the rendered pane when the document has images Markdown Studio isn't allowed to read yet.
struct ImageAccessBar: View {
    let controller: EditorController
    let access: any FolderAccessing
    let documentURL: URL?
    /// HTML pages also load stylesheets and other files from their folder.
    var isHTML = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "photo.badge.exclamationmark")
                .foregroundStyle(.secondary)
            Text(isHTML ? LocalFilesText.htmlAccessBarMessage : LocalFilesText.markdownAccessBarMessage)
                .font(.callout)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer()
            Button(LocalFilesText.notNowButton) { controller.isImageAccessNeeded = false }
                .buttonStyle(.borderless)
            Button(LocalFilesText.allowAccessButton) {
                Task {
                    let folder = documentURL?.deletingLastPathComponent() ?? FileManager.default.homeDirectoryForCurrentUser
                    if await access.requestAccess(startingAt: folder, in: controller.webView?.window) {
                        controller.isImageAccessNeeded = false
                        controller.reloadImages()
                    }
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 34)
        .background(.bar)
    }
}
