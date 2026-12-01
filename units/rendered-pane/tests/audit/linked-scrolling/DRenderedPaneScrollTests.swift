// linked-scrolling#6.1-6.3, 8.4, 9.1: the rendered pane as a LineScrollable and its re-render reports.
import AppKit
import Foundation
import Testing
import LinkedScrollingContract
import RenderedPaneContract

@Suite("linked-scrolling rendered pane")
struct DRenderedPaneScrollTests {
    private static var longMarkdown: String {
        (0..<150).map { "Paragraph \($0) with some words to fill the line." }.joined(separator: "\n\n")
    }

    // clear-clause: linked-scrolling#5.1
    @Test("linked-scrolling#5.1: the pane registers with the scroll coordinator as the rendered pane")
    func registers() async {
        let r = await DRenderedRig(content: .markdown, text: "text"); defer { r.close() }
        #expect(r.pane != nil, "clause 5.1: expected a LineScrollable registered as .rendered")
    }

    // clear-clause: linked-scrolling#8.3
    @Test("linked-scrolling#8.3: scroll(toLine:) and currentLine() agree")
    func roundTrip() async {
        let r = await DRenderedRig(content: .markdown, text: Self.longMarkdown); defer { r.close() }
        guard let pane = r.pane else { Issue.record("no pane"); return }
        for line in [0.0, 10.5, 77.25, 200] {
            pane.scroll(toLine: line)
            let ok = await dWaitAsync { abs((await pane.currentLine()) - line) < 0.5 }
            let got = await pane.currentLine()
            #expect(ok, "clause 8.3: after scroll(toLine: \(line)) expected currentLine near \(line), got \(got)")
        }
    }

    // clear-clause: linked-scrolling#9.1
    @Test("linked-scrolling#9.1: requests that arrive while one is applied keep only the latest")
    func coalescing() async {
        let r = await DRenderedRig(content: .markdown, text: Self.longMarkdown); defer { r.close() }
        guard let pane = r.pane else { return }
        await r.js("window.__dLog = []; const original = window.scrollToLine; window.scrollToLine = function (l) { window.__dLog.push(l); return original.apply(this, arguments) }; return null")
        for line in [10.0, 11, 12, 13] { pane.scroll(toLine: line) }
        let ok = await dWaitAsync { (await r.string("return JSON.stringify(window.__dLog)"))?.contains("13") == true }
        await r.wait(ms: 100)
        let log = await r.string("return JSON.stringify(window.__dLog)")
        #expect(ok && log == "[10,13]", "clause 9.1: requests for 10, 11, 12, 13 expected the page to scroll to 10 then 13, got \(String(describing: log))")
    }

    // clear-clause: linked-scrolling#9.1
    @Test("linked-scrolling#9.1: a later request after the queue drained is applied")
    func coalescingResumes() async {
        let r = await DRenderedRig(content: .markdown, text: Self.longMarkdown); defer { r.close() }
        guard let pane = r.pane else { return }
        await r.js("window.__dLog = []; const original = window.scrollToLine; window.scrollToLine = function (l) { window.__dLog.push(l); return original.apply(this, arguments) }; return null")
        pane.scroll(toLine: 20)
        _ = await dWaitAsync { (await r.string("return JSON.stringify(window.__dLog)")) == "[20]" }
        pane.scroll(toLine: 30)
        let ok = await dWaitAsync { (await r.string("return JSON.stringify(window.__dLog)")) == "[20,30]" }
        let log = await r.string("return JSON.stringify(window.__dLog)")
        #expect(ok, "clause 9.1: expected [20, 30], got \(String(describing: log))")
    }

    // clear-clause: linked-scrolling#6.3
    @Test("linked-scrolling#6.3: a Markdown page that finishes loading reports a re-render")
    func markdownLoadReports() async {
        let r = await DRenderedRig(content: .markdown, text: "# Title\n\ntext"); defer { r.close() }
        let ok = await dWait { r.scroll.reloads >= 1 }
        #expect(ok, "clause 6.3: expected renderedPaneDidReload after the page loaded, got \(r.scroll.reloads)")
    }

    // clear-clause: linked-scrolling#6.3
    @Test("linked-scrolling#6.3: an HTML page loaded or reloaded reports a re-render")
    func htmlLoadReports() async {
        let r = await DRenderedRig(content: .html(runsScripts: false), text: dHTMLSource(["text"])); defer { r.close() }
        var ok = await dWait { r.scroll.reloads >= 1 }
        #expect(ok, "clause 6.3: expected renderedPaneDidReload after the HTML page loaded, got \(r.scroll.reloads)")
        let before = r.scroll.reloads
        r.host.setContent(.html(runsScripts: true))
        await r.host.waitUntilShown()
        ok = await dWait { r.scroll.reloads > before }
        #expect(ok, "clause 6.3: expected a report after the page reloaded with scripts on, got \(r.scroll.reloads) (was \(before))")
    }

    // clear-clause: linked-scrolling#6.1
    @Test("linked-scrolling#6.1: showing new source while the pane has no focus reports a re-render")
    func newSourceReports() async {
        let r = await DRenderedRig(content: .markdown, text: "one"); defer { r.close() }
        _ = await dWait { r.scroll.reloads >= 1 }
        let before = r.scroll.reloads
        r.host.show("one\n\ntwo")
        await r.host.waitUntilShown()
        let ok = await dWait { r.scroll.reloads > before }
        #expect(ok, "clause 6.1: expected renderedPaneDidReload for new source, got \(r.scroll.reloads) (was \(before))")
    }

    // clear-clause: linked-scrolling#6.2
    @Test("linked-scrolling#6.2: showing new source while the pane has keyboard focus asks for no alignment", .disabled("BACKLOG: needs a key, visible window"))
    func focusedNoReport() async {
        let r = await DRenderedRig(content: .markdown, text: "one"); defer { r.close() }
        _ = await dWait { r.scroll.reloads >= 1 }
        await r.focusPage()
        let before = r.scroll.reloads
        r.host.show("one\n\ntwo")
        await r.host.waitUntilShown()
        await r.wait(ms: 300)
        #expect(r.scroll.reloads == before, "clause 6.2: a focused rendered pane must not ask for alignment, reloads \(before) -> \(r.scroll.reloads)")
    }

    // clear-clause: linked-scrolling#4.1
    @Test("linked-scrolling#4.1: a user scroll in the page is reported to the coordinator as the rendered pane", .disabled("BACKLOG: needs a key, visible window"))
    func userScrollReported() async {
        let r = await DRenderedRig(content: .markdown, text: Self.longMarkdown); defer { r.close() }
        await r.wait(ms: 300)
        r.scroll.clear()
        await r.js("window.scrollTo(0, 900); return null")
        let ok = await dWait { !r.scroll.reports.isEmpty }
        let line = await r.pane?.currentLine() ?? -1
        #expect(ok && r.scroll.reports.last?.pane == .rendered && abs((r.scroll.reports.last?.line ?? -9) - line) < 0.5,
                "clause 4.1/8.4: expected a report of the current line \(line) for .rendered, got \(r.scroll.reports)")
    }

    // clear-clause: linked-scrolling#8.4
    @Test("linked-scrolling#8.4: the scroll the pane asked for is not reported back")
    func ownScrollNotReported() async {
        let r = await DRenderedRig(content: .markdown, text: Self.longMarkdown); defer { r.close() }
        await r.wait(ms: 300)
        r.scroll.clear()
        r.pane?.scroll(toLine: 40)
        await r.wait(ms: 400)
        #expect(r.scroll.reports.isEmpty, "clause 8.4: scroll(toLine: 40) expected no report, got \(r.scroll.reports)")
    }
}
