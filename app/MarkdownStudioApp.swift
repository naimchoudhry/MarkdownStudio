// clear-implements: document-files#2.2
// clear-implements: document-files#4.6
// clear-implements: document-window#1.3
// clear-implements: help#2.1
// clear-implements: help#4.1
// The composition root: wires each unit's implementation to the others through their contracts.
import DocumentFiles
import DocumentWindowContract
import Help
import HelpContract
import SwiftUI

@main
struct MarkdownStudioApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    private var services: AppServices { appDelegate.services }

    var body: some Scene {
        // DocumentGroup saves an opened document back to its own file and type (document-files#2.2).
        DocumentGroup(newDocument: DocumentFilesUnit.Document()) { file in
            DocumentWindowView(document: file.$document, fileURL: file.fileURL, services: services)
        }
        .defaultSize(width: DocumentWindowLayout.defaultWidth, height: DocumentWindowLayout.defaultHeight)
        .commands {
            FormatCommands(front: services.frontDocument)
            FindCommands(front: services.frontDocument)
            ViewCommands(front: services.frontDocument, services: services)
            OpenCommands(placement: services.placement)
            RevertCommands(front: services.frontDocument)
            HelpCommands(navigation: services.guideNavigation)
        }

        Window(HelpWindows.guideWindowTitle, id: HelpWindows.guideWindowID) {
            HelpUnit.makeGuideView(navigation: services.guideNavigation, render: services.renderReadOnly)
        }
        .defaultSize(width: HelpWindows.guideDefaultWidth, height: HelpWindows.guideDefaultHeight)

        Window(HelpWindows.versionHistoryWindowTitle, id: HelpWindows.versionHistoryWindowID) {
            HelpUnit.makeVersionHistoryView(markdown: services.versionHistoryMarkdown, render: services.renderReadOnly)
        }
        .defaultSize(width: HelpWindows.versionHistoryDefaultWidth, height: HelpWindows.versionHistoryDefaultHeight)
    }
}
