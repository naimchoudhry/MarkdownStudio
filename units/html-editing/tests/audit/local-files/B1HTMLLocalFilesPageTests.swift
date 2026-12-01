import Foundation
import Testing
import WebKit
import HTMLEditingContract
import HTMLEditing

// local-files, Requirement 3.3: the HTML editing script's reloadImages loads images and stylesheet links again.

@MainActor
struct B1HTMLLocalFilesPageTests {
    static let base = "localfile://file/Users/me/Docs/"
    static let source = """
    <!doctype html>
    <html><head><link rel="stylesheet" href="css/site.css"><title>t</title></head>
    <body><p>Hello</p><img id="a" src="images/a.png"><img id="b" src="b.png"></body></html>
    """

    private func imagesLoaded(_ page: B1HTMLPage) async -> Bool {
        let value = try? await page.webView.b1Call("const imgs = Array.from(document.images); return imgs.length === 2 && imgs.every(i => i.complete && i.naturalWidth > 0)")
        return value as? Bool ?? false
    }

    private func stylesheetApplied(_ page: B1HTMLPage) async -> Bool {
        let value = try? await page.webView.b1Call("return getComputedStyle(document.body).color === 'rgb(1, 2, 3)'")
        return value as? Bool ?? false
    }

    // clear-clause: local-files#3.3
    @Test("local-files#3.3: reloadImages loads images and stylesheet links again, without counting as an edit")
    func reloadsImagesAndStylesheets() async throws {
        let page = try await B1HTMLPage(source: Self.source, baseURL: Self.base, allowsAccess: false)
        _ = await b1WaitUntil { page.scheme.requests.count >= 3 }
        #expect(!(await imagesLoaded(page)), "clause 3.3: images should not have loaded while blocked")
        #expect(!(await stylesheetApplied(page)), "clause 3.3: the stylesheet should not apply while blocked")
        let requestsBefore = page.scheme.requests.count
        let postedBefore = page.log.count(HTMLEditorMessage.source.rawValue)

        page.scheme.allows = true
        try await page.reloadImages()
        let images = await b1WaitUntil { await imagesLoaded(page) }
        let sheet = await b1WaitUntil { await stylesheetApplied(page) }
        #expect(images, "clause 3.3: every image should load after reloadImages once access is given")
        #expect(sheet, "clause 3.3: the stylesheet link should load again after reloadImages")
        #expect(page.scheme.requests.suffix(from: requestsBefore).contains("localfile://file/Users/me/Docs/css/site.css"), "clause 3.3: the stylesheet should be requested again, requests \(Array(page.scheme.requests.suffix(from: requestsBefore)))")
        #expect(page.scheme.requests.suffix(from: requestsBefore).contains("localfile://file/Users/me/Docs/images/a.png"), "clause 3.3: images/a.png should be requested again")
        #expect(page.log.count(HTMLEditorMessage.source.rawValue) == postedBefore, "clause 3.3: reloading must not post the source (not an edit)")
    }

    // clear-clause: local-files#1.3
    @Test("local-files#1.3: relative stylesheets and images resolve against the page's base URL")
    func relativeFilesResolve() async throws {
        let page = try await B1HTMLPage(source: Self.source, baseURL: Self.base)
        let sheet = await b1WaitUntil { await stylesheetApplied(page) }
        let images = await b1WaitUntil { await imagesLoaded(page) }
        #expect(sheet, "clause 1.3: css/site.css should load as localfile://file/Users/me/Docs/css/site.css, requests \(page.scheme.requests)")
        #expect(images, "clause 1.3: the images should load, requests \(page.scheme.requests)")
        #expect(page.scheme.requests.contains("localfile://file/Users/me/Docs/css/site.css"), "clause 1.3: expected a request for css/site.css, got \(page.scheme.requests)")
    }
}
