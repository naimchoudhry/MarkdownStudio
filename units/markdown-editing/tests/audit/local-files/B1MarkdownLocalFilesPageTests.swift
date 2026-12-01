import Foundation
import Testing
import WebKit
import MarkdownEditingContract
import MarkdownEditing

// local-files, Requirements 1.2 and 3.3: the Markdown editor page's setBaseURL and reloadImages.

@MainActor
struct B1MarkdownLocalFilesPageTests {
    static let base = "localfile://file/Users/me/Docs/"
    static let photo = "localfile://file/Users/me/Docs/images/photo.png"

    // clear-clause: local-files#1.2
    @Test("local-files#1.2: relative image paths resolve against the base URL, and nothing is rewritten")
    func relativeImagesResolve() async throws {
        let page = try await B1EditorPage()
        let markdown = "![p](images/photo.png)"
        try await page.setBaseURL(Self.base)
        try await page.setMarkdown(markdown)
        let loaded = await b1WaitUntil { await page.allImagesLoaded() }
        let resolved = try await page.string("return document.querySelector('#editor img').src")
        let attribute = try await page.string("return document.querySelector('#editor img').getAttribute('src')")
        #expect(resolved == Self.photo, "clause 1.2: the image should resolve to \(Self.photo), got \(resolved)")
        #expect(attribute == "images/photo.png", "clause 1.2: the src attribute must not be rewritten, got \(attribute.debugDescription)")
        #expect(page.scheme.requests.contains(Self.photo), "clause 1.2: the page should have requested \(Self.photo), requested \(page.scheme.requests)")
        #expect(loaded, "clause 1.2: the image served for the localfile: URL should have loaded")
        let written = try await page.string("return Markdown.fromDOM(document.getElementById('editor'))")
        #expect(written == markdown + "\n", "clause 1.2: the Markdown must still read images/photo.png, got \(written.debugDescription)")
        #expect(page.log.count(MarkdownEditorMessage.markdown.rawValue) == 0, "clause 1.2: showing images must not post Markdown, posted \(page.log.count(MarkdownEditorMessage.markdown.rawValue)) times")
    }

    // clear-clause: local-files#1.2
    @Test("local-files#1.2: the base can be set after the document is shown, and changes nothing in the Markdown")
    func baseAfterDocument() async throws {
        let page = try await B1EditorPage()
        try await page.setMarkdown("![p](images/photo.png)\n\n![q](other/q.png)")
        let before = try await page.string("return document.getElementById('editor').innerHTML")
        let postedBefore = page.log.count(MarkdownEditorMessage.markdown.rawValue)
        try await page.setBaseURL(Self.base)
        let srcs = try await page.string("return JSON.stringify(Array.from(document.querySelectorAll('#editor img')).map(i => [i.getAttribute('src'), i.src]))")
        #expect(srcs == "[[\"images/photo.png\",\"\(Self.photo)\"],[\"other/q.png\",\"localfile://file/Users/me/Docs/other/q.png\"]]", "clause 1.2: expected both images resolved against the base, got \(srcs)")
        let after = try await page.string("return document.getElementById('editor').innerHTML")
        #expect(after == before, "clause 1.2: the page's content must not change when the base is set.\nbefore: \(before)\nafter: \(after)")
        #expect(page.log.count(MarkdownEditorMessage.markdown.rawValue) == postedBefore, "clause 1.2: setting the base must not write Markdown")
    }

    // clear-clause: local-files#1.2
    @Test("local-files#1.2: an empty base URL removes the base")
    func emptyBaseRemoves() async throws {
        let page = try await B1EditorPage()
        try await page.setMarkdown("![p](images/photo.png)")
        try await page.setBaseURL(Self.base)
        let withBase = try await page.string("return document.baseURI")
        #expect(withBase == Self.base, "clause 1.2: baseURI should be \(Self.base) after setBaseURL, got \(withBase)")
        try await page.setBaseURL("")
        let without = try await page.string("return document.baseURI")
        #expect(!without.hasPrefix("localfile:"), "clause 1.2: baseURI should no longer be the localfile base after setBaseURL(\"\"), got \(without)")
        let resolved = try await page.string("return document.querySelector('#editor img').src")
        #expect(!resolved.hasPrefix("localfile:"), "clause 1.2: images must not resolve against the removed base, got \(resolved)")
        let attribute = try await page.string("return document.querySelector('#editor img').getAttribute('src')")
        #expect(attribute == "images/photo.png", "clause 1.2: src must not change, got \(attribute)")
    }

    // clear-clause: local-files#1.2
    @Test("local-files#1.2: property: images resolve against any folder's base URL")
    func resolvesAgainstAnyBase() async throws {
        let page = try await B1EditorPage()
        try await page.setMarkdown("![p](images/photo.png)")
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let parts = ["Users", "me", "My%20Docs", "%C3%A9", "a-b", "x.y", "%F0%9F%98%80", "Docs"]
        for _ in 0..<40 {
            let base = "localfile://file/" + (0..<rng.b1Int(1...5)).map { _ in rng.b1Pick(parts) }.joined(separator: "/") + "/"
            try await page.setBaseURL(base)
            let resolved = try await page.string("return document.querySelector('#editor img').src")
            #expect(resolved == base + "images/photo.png", "clause 1.2 (seed \(seed)): with base \(base) expected \(base)images/photo.png, got \(resolved)")
        }
    }

    // clear-clause: local-files#3.3
    @Test("local-files#3.3: reloadImages loads every image again, and is not an edit")
    func reloadImagesLoadsAgain() async throws {
        let page = try await B1EditorPage()
        page.scheme.allows = false
        try await page.setBaseURL(Self.base)
        try await page.setMarkdown("![a](images/a.png)\n\n![b](images/b.png)\n\n![c](c.png)")
        _ = await b1WaitUntil { page.scheme.requests.count >= 3 }
        #expect(!(await page.allImagesLoaded()), "clause 3.3: images should not have loaded while blocked")
        let requestsBefore = page.scheme.requests.count
        let postedBefore = page.log.count(MarkdownEditorMessage.markdown.rawValue)
        let stateBefore = try await page.string("return document.getElementById('editor').innerHTML")

        page.scheme.allows = true
        try await page.reloadImages()
        let loaded = await b1WaitUntil { await page.allImagesLoaded() }
        #expect(loaded, "clause 3.3: every image should load after reloadImages once access is given")
        #expect(page.scheme.requests.count >= requestsBefore + 3, "clause 3.3: expected a new request for each of the 3 images, got \(page.scheme.requests.count - requestsBefore)")
        #expect(page.log.count(MarkdownEditorMessage.markdown.rawValue) == postedBefore, "clause 3.3: reloading images must not post Markdown (not an edit)")
        let after = try await page.string("return document.getElementById('editor').innerHTML")
        #expect(after == stateBefore, "clause 3.3: the document's HTML must not change.\nbefore: \(stateBefore)\nafter: \(after)")
        let written = try await page.string("return Markdown.fromDOM(document.getElementById('editor'))")
        #expect(written == "![a](images/a.png)\n\n![b](images/b.png)\n\n![c](c.png)\n", "clause 3.3: the Markdown must be unchanged, got \(written.debugDescription)")
    }

    // clear-clause: local-files#3.1, local-files#3.2
    @Test("local-files#3.1: a blocked image request shows the access bar (rendered pane); Not Now hides it until the next blocked request", .disabled("BACKLOG: needs a UI scenario test; the bar belongs to the rendered pane (see RenderedPaneAudit)"))
    func accessBarScenario() {}
}
