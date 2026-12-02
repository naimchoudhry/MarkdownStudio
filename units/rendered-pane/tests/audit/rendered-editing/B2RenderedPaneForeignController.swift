import AppKit
import Foundation
import Observation
import SwiftUI
import Testing
import WebKit
import LocalFilesContract
import RenderedPaneContract
import RenderedPane

// rendered-editing#10.3: the pane works with any controller that conforms to EditorControlling, through the protocol
// alone.

/// A controller written from the `EditorControlling` contract only: its own class, which the pane has never seen.
@MainActor
@Observable
final class B10TestController: EditorControlling {
    var formattingState = FormattingState()
    var isEditingLink = false
    var runsScripts = false
    var isImageAccessNeeded = false
    @ObservationIgnored weak var editor: (any RenderedEditorCommanding)?

    func perform(_ command: EditorCommand) { editor?.run(command) }
    func toggleBulletList() { perform(formattingState.list == .bullet ? .removeList : .bullets(.disc)) }
    func toggleNumberedList() { perform(formattingState.list == .ordered ? .removeList : .numberedList) }
}

@Suite("rendered-editing: the pane with a controller of another class")
@MainActor
struct B2ForeignControllerTests {
    // clear-clause: rendered-editing#10.3
    @Test("rendered-editing#10.3: the pane attaches its editor to the controller it was given")
    func attachesEditor() async throws {
        let controller = B10TestController()
        #expect(controller.editor == nil, "clause 10.3: a fresh test controller has no editor")
        let h = await B2Host.ready(text: "a word b\n", controller: controller)
        let attached = await b2Wait { controller.editor != nil }
        #expect(attached, "clause 10.3: once the page has loaded, controller.editor should not be nil")
        _ = h
    }

    // clear-clause: rendered-editing#10.3
    @Test("rendered-editing#10.3: perform(.bold) with \"word\" selected writes \"a **word** b\\n\" and the controller's formattingState.bold becomes true")
    func performBoldAndState() async throws {
        let controller = B10TestController()
        let h = await B2Host.ready(text: "a word b\n", controller: controller)
        _ = await b2Wait { controller.editor != nil }
        try await h.select("word")
        controller.perform(.bold)
        let written = await b2Wait { h.written.last == "a **word** b\n" }
        #expect(written, "clause 10.3: expected \"a **word** b\\n\", got \(h.written)")
        let bold = await b2Wait { controller.formattingState.bold }
        #expect(bold, "clause 10.3: controller.formattingState.bold should become true, state is \(controller.formattingState)")
    }

    // clear-clause: rendered-editing#10.3
    @Test("rendered-editing#10.3: the pane publishes the formatting state in the given controller as the selection moves")
    func publishesFormattingState() async throws {
        let controller = B10TestController()
        let h = await B2Host.ready(text: "a **word** b\n\n## Title\n", controller: controller)
        try await h.caret(after: "wo")
        let bold = await b2Wait { controller.formattingState.bold }
        #expect(bold, "clause 10.3: inside bold text formattingState.bold should be true, state is \(controller.formattingState)")
        try await h.caret(after: "Tit")
        let title = await b2Wait { controller.formattingState.textStyle == .title2 && !controller.formattingState.bold }
        #expect(title, "clause 10.3: in a Title 2 formattingState.textStyle should be title2 and bold false, state is \(controller.formattingState)")
    }

    // clear-clause: rendered-editing#10.3, local-files#3.1
    @Test("rendered-editing#10.3: a blocked image sets isImageAccessNeeded on the given controller", .timeLimit(.minutes(1)))
    func imageAccessNeeded() async throws {
        let controller = B10TestController()
        let server = B1FakeFileServer()
        let host = B1Host(content: .markdown, documentPath: "/Users/me/Docs/note.md", server: server, controller: controller)
        #expect(controller.isImageAccessNeeded == false, "clause 10.3: the bar should not be needed before a request is blocked")
        await host.show("![p](images/photo.png)")
        let needed = await b1WaitUntil { controller.isImageAccessNeeded }
        #expect(needed, "clause 10.3: with nothing allowed, controller.isImageAccessNeeded should become true (blocked requests: \(server.blockedCount))")
    }

    /// Puts the whole pane for an HTML document in `window`.
    private func hostPane(_ controller: any EditorControlling, text: String, window: NSWindow) {
        let server = B1FakeFileServer()
        server.allowed = ["/Users/me/Docs"]
        let configuration = RenderedPaneConfiguration(
            kind: .html, documentURL: URL(fileURLWithPath: "/Users/me/Docs/page.html"), zoom: 1, controller: controller,
            find: nil, scroll: nil, localFiles: RenderedPaneLocalFiles(access: B1FixedAccessForPane(server: server), server: server),
            resources: B1Host.resources(), leadingAccessory: nil, opener: B1RecordingOpener())
        let view = NSHostingView(rootView: RenderedPaneUnit.makeRenderedPane(text: .constant(text), configuration: configuration))
        view.frame = NSRect(x: 0, y: 0, width: 800, height: 600)
        window.contentView = view
        window.orderFrontRegardless()
        view.layoutSubtreeIfNeeded()
    }

    private func findWebView(in view: NSView) -> WKWebView? {
        if let web = view as? WKWebView { return web }
        for sub in view.subviews { if let found = findWebView(in: sub) { return found } }
        return nil
    }

    private func paneRuns(scripts: Bool) async throws -> (web: WKWebView?, ran: String) {
        _ = NSApplication.shared
        let controller = B10TestController()
        controller.runsScripts = scripts
        let window = NSWindow(contentRect: NSRect(x: -3000, y: -3000, width: 800, height: 600), styleMask: [.titled], backing: .buffered, defer: false)
        defer { window.orderOut(nil) }
        hostPane(controller, text: "<!doctype html><html><body><p id=\"p\">page</p><script>window.__b1ran = 1</script></body></html>", window: window)
        var web: WKWebView?
        _ = await b2Wait(timeout: .seconds(8)) {
            web = self.findWebView(in: window.contentView!)
            return web != nil
        }
        guard let web else { return (nil, "no web view") }
        var ran = "?"
        // The page has loaded once its paragraph exists; then the script has run or it never will.
        let loaded = await b2WaitAsync(timeout: .seconds(8)) {
            ((try? await web.callAsyncJavaScript("return !!document.getElementById('p')", contentWorld: .page)) as? Bool) == true
        }
        if loaded { ran = String((try? await web.callAsyncJavaScript("return String(window.__b1ran)", contentWorld: .page)) as? String ?? "?") }
        else { ran = "page never loaded" }
        return (web, ran)
    }

    // clear-clause: rendered-editing#10.3
    @Test("rendered-editing#10.3: a test controller with runsScripts true gives makeRenderedPane an HTML page with its scripts running", .timeLimit(.minutes(2)))
    func paneRunsScriptsWhenControllerSays() async throws {
        let result = try await paneRuns(scripts: true)
        #expect(result.web != nil, "clause 10.3: the pane should hold a web view")
        #expect(result.ran == "1", "clause 10.3: with controller.runsScripts true the page's script should have run (window.__b1ran = 1), got \(result.ran)")
    }

    // clear-clause: rendered-editing#10.3
    @Test("rendered-editing#10.3: a test controller with runsScripts false gives makeRenderedPane an HTML page with its scripts off", .timeLimit(.minutes(2)))
    func paneKeepsScriptsOff() async throws {
        let result = try await paneRuns(scripts: false)
        #expect(result.web != nil, "clause 10.3: the pane should hold a web view")
        #expect(result.ran == "undefined", "clause 10.3: with controller.runsScripts false no script should run, got \(result.ran)")
    }
}

/// Like `b2Wait`, for a condition that has to await.
@MainActor
func b2WaitAsync(timeout: Duration = .seconds(2), poll: Duration = .milliseconds(20), _ condition: () async -> Bool) async -> Bool {
    let clock = ContinuousClock()
    let end = clock.now + timeout
    while clock.now < end {
        if await condition() { return true }
        try? await Task.sleep(for: poll)
    }
    return await condition()
}
