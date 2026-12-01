import Foundation
import Testing
import WebKit
import HTMLEditingContract
import HTMLEditing

// web-content-safety, Requirement 1.3: the HTML editing script lives in its own content world.

@MainActor
struct B1HTMLScriptSafetyTests {
    // clear-clause: web-content-safety#1.3
    @Test("web-content-safety#1.3: the content world is named MarkdownStudio")
    func worldName() {
        #expect(HTMLEditingScript.contentWorldName == "MarkdownStudio", "clause 1.3: expected world name MarkdownStudio, got \(HTMLEditingScript.contentWorldName)")
    }

    // clear-clause: web-content-safety#1.3
    @Test("web-content-safety#1.3: installed in its own world, the script's functions are there and the page's world sees none of them")
    func scriptOnlyInItsWorld() async throws {
        let source = "<!doctype html><html><body><p>x</p><script>window.__b1probe = [typeof window.adoptSource, typeof window.editorCommand, typeof window.setSource, typeof window.reloadImages]</script></body></html>"
        let page = try await B1HTMLPage(source: source, baseURL: "localfile://file/Users/me/Docs/", editable: false)
        let inWorld = try await page.webView.b1Call("return [typeof window.adoptSource, typeof window.editorCommand, typeof window.setSource, typeof window.reloadImages]", world: page.world) as? [String]
        #expect(inWorld == ["function", "function", "function", "function"], "clause 1.3: the script should define its functions in its own world, got \(String(describing: inWorld))")
        let inPage = try await page.webView.b1Call("return [typeof window.adoptSource, typeof window.editorCommand, typeof window.setSource, typeof window.reloadImages]") as? [String]
        #expect(inPage == ["undefined", "undefined", "undefined", "undefined"], "clause 1.3: the page's world must not see the script's functions, got \(String(describing: inPage))")
        let probe = try await page.webView.b1Call("return window.__b1probe") as? [String]
        #expect(probe == ["undefined", "undefined", "undefined", "undefined"], "clause 1.3: the page's own script saw the editing functions: \(String(describing: probe))")
    }

    // clear-clause: web-content-safety#1.3
    @Test("web-content-safety#1.3: the page's world has no message handlers of the script, so its scripts can't post its messages")
    func handlersOnlyInItsWorld() async throws {
        let page = try await B1HTMLPage(source: "<!doctype html><html><body><p>x</p></body></html>", baseURL: "localfile://file/Users/me/Docs/", editable: false)
        let pageSees = try await page.webView.b1Call("return [typeof (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.markdown), typeof (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.openLink)]") as? [String]
        #expect(pageSees == ["undefined", "undefined"], "clause 1.3: the page's world must not see the handlers, got \(String(describing: pageSees))")
        let before = page.log.messages.count
        _ = try? await page.webView.b1Call("window.webkit.messageHandlers.markdown.postMessage('<p>evil</p>')")
        _ = await b1WaitUntil(seconds: 0.2) { false }
        #expect(page.log.messages.count == before, "clause 1.3: a page script posted a message to the app")
    }
}
