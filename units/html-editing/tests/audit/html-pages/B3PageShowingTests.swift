import Foundation
import Testing
import HTMLEditingContract
import HTMLEditing
import FindReplaceContract
import LinkedScrollingContract

// Requirements 1.3, 1.4 and 3.2-3.4: how the editing script shows the page, with scripts off (editable) and on.

@MainActor
@Suite("HTMLEditingAudit html-pages showing the page and Run Scripts")
struct B3PageShowingTests {

    private let placeholderCount = "document.querySelectorAll('template[data-markdown-studio-script]').length"

    // clear-clause: html-pages#1.3
    @Test("html-pages#1.3: a script is shown as one empty inert template and does not run")
    func scriptShownAsTemplate() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load("<p>x</p><script>document.write('hi')</script>")
        let text = try await page.string("return document.body.innerText.trim();")
        #expect(text == "x", "clause 1.3: expected the page to show only \"x\", got \(text.debugDescription)")
        let templates = try await page.int("return \(placeholderCount);")
        #expect(templates == 1, "clause 1.3: expected 1 template[data-markdown-studio-script], got \(templates)")
        let scripts = try await page.int("return document.querySelectorAll('script').length;")
        #expect(scripts == 0, "clause 1.3: expected no script elements while editing, got \(scripts)")
        let content = try await page.int("const t = document.querySelector('template[data-markdown-studio-script]'); return t.content.childNodes.length + t.childNodes.length;")
        #expect(content == 0, "clause 1.3: expected an empty template, got \(content) child nodes")
        let tag = "\(HTMLEditingScript.scriptPlaceholderElement)[\(HTMLEditingScript.scriptPlaceholderAttribute)]"
        #expect(tag == "template[data-markdown-studio-script]", "clause 1.3: contract names \(tag)")
    }

    // clear-clause: html-pages#1.3
    @Test("html-pages#1.3: the script is not dropped from the source by an edit")
    func scriptStaysInSource() async throws {
        let source = "<p>x</p><script>document.write('hi')</script>"
        let result = try await b3Edit(source) { try await B3JS.type($0, at: 0, text: "y") }
        let expected = "<p>xy</p><script>document.write('hi')</script>"
        #expect(result == expected, "clause 1.3: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#1.3
    @Test("html-pages#1.3: the page is otherwise exactly as parsed from the source (generated pages)")
    func pageOtherwiseAsParsed() async throws {
        var rng = B3Rng.fromEnvironment(salt: 11)
        var generator = B3PageGenerator(rng: rng)
        let seed = rng.seed
        let page = B3Page()
        defer { page.tearDown() }
        var failures = 0
        for caseNumber in 0..<50 {
            let model = generator.rng.chance(70) ? generator.fullPage() : generator.fragment()
            try await page.load(model.source)
            // The page's DOMParser drops scripts (scripts are off), so put a comment where each script is in the
            // source text before parsing, and the same comment where each placeholder is in the live body.
            var bytes = Array(model.source.utf8)
            for raw in model.raws.filter({ $0.kind == .script }).sorted(by: { $0.range.lowerBound > $1.range.lowerBound }) {
                bytes.replaceSubrange(raw.range, with: Array("<!--B3S-->".utf8))
            }
            let substituted = String(decoding: bytes, as: UTF8.self)
            let same = try await page.bool("""
            const doc = new DOMParser().parseFromString(source, 'text/html');
            const live = document.body.cloneNode(true);
            live.querySelectorAll('template[data-markdown-studio-script]').forEach(t => t.replaceWith(document.createComment('B3S')));
            return doc.body.innerHTML === live.innerHTML;
            """, ["source": substituted])
            let scripts = try await page.int("return document.querySelectorAll('script').length;")
            let templates = try await page.int("return \(placeholderCount);")
            if !same || scripts != 0 || templates != model.scripts.count {
                failures += 1
                if failures <= 3 {
                    Issue.record("clause 1.3: seed \(seed) case \(caseNumber): same=\(same) scripts=\(scripts) templates=\(templates) expected \(model.scripts.count); source \(model.source.debugDescription)")
                }
            }
        }
        #expect(failures == 0, "clause 1.3: \(failures) cases failed (seed \(seed))")
        _ = rng.next()
    }

    // MARK: 1.4

    private func longPage(word: String, title: String) -> String {
        var s = "<!doctype html>\n<html>\n<head>\n<title>\(title)</title>\n<style>p { margin: 20px 0; }</style>\n</head>\n<body>\n"
        for i in 0..<120 { s += "<p>Paragraph \(i) \(i == 60 ? word : "text") with some words in it</p>\n" }
        return s + "</body>\n</html>"
    }

    // clear-clause: html-pages#1.4
    @Test("html-pages#1.4: setSource shows new source in place, without reloading, keeping the scroll position")
    func setSourceInPlace() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load(longPage(word: "first", title: "T"))
        _ = try await page.run("window.scrollTo(0, 1500); window.__b3 = 'alive'; document.head.__b3 = 'head';")
        try await Task.sleep(for: .milliseconds(100))
        let before = try await page.int("return Math.round(window.scrollY);")
        #expect(before > 500, "setup: expected the page to scroll, got \(before)")
        _ = try await page.run("window.setSource(source);", ["source": longPage(word: "second", title: "T")])
        try await Task.sleep(for: .milliseconds(100))
        let shown = try await page.bool("return document.body.innerText.includes('Paragraph 60 second');")
        #expect(shown, "clause 1.4: expected the new word to show at once")
        let after = try await page.int("return Math.round(window.scrollY);")
        #expect(abs(after - before) <= 2, "clause 1.4: expected scroll position \(before) kept, got \(after)")
        let alive = try await page.string("return String(window.__b3);")
        #expect(alive == "alive", "clause 1.4: expected no reload of the page, but its state was reset (\(alive))")
        let head = try await page.string("return String(document.head.__b3);")
        #expect(head == "head", "clause 1.4: expected the unchanged head not to be replaced (\(head))")
        #expect(page.sources.isEmpty, "clause 1.4: showing source in place is not an edit and writes nothing, got \(page.sources.count)")
    }

    // clear-clause: html-pages#1.4
    @Test("html-pages#1.4: the head is replaced when it changed")
    func setSourceReplacesChangedHead() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load(longPage(word: "first", title: "Old"))
        _ = try await page.run("document.head.__b3 = 'head';")
        _ = try await page.run("window.setSource(source);", ["source": longPage(word: "first", title: "New")])
        try await Task.sleep(for: .milliseconds(100))
        let title = try await page.string("return document.title;")
        #expect(title == "New", "clause 1.4: expected the changed head shown, got title \(title.debugDescription)")
    }

    // clear-clause: html-pages#1.4
    @Test("html-pages#1.4: setSource with the source the page already shows does nothing")
    func setSourceSameDoesNothing() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        let source = longPage(word: "first", title: "T")
        try await page.load(source)
        _ = try await page.run("document.body.__b3 = 'body'; document.querySelector('p').__b3 = 'p';")
        _ = try await page.run("window.setSource(source);", ["source": source])
        let body = try await page.string("return String(document.querySelector('p').__b3);")
        #expect(body == "p", "clause 1.4: expected nothing replaced when the source is the one shown, got \(body)")
        let writes = await page.writes(during: .milliseconds(300))
        #expect(writes.isEmpty, "clause 1.4: expected no write, got \(writes.count)")
    }

    // clear-clause: html-pages#1.4
    @Test("html-pages#1.4: typing a word into a paragraph of the source shows it at once, scroll kept (repeated)")
    func setSourceRepeatedTyping() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        var current = longPage(word: "", title: "T")
        try await page.load(current)
        _ = try await page.run("window.scrollTo(0, 1200);")
        try await Task.sleep(for: .milliseconds(100))
        let before = try await page.int("return Math.round(window.scrollY);")
        for letter in ["h", "he", "hel", "hell", "hello"] {
            current = longPage(word: letter, title: "T")
            _ = try await page.run("window.setSource(source);", ["source": current])
            let shown = try await page.bool("return document.body.innerText.includes('Paragraph 60 \(letter) with');")
            #expect(shown, "clause 1.4: expected \(letter) shown at once")
        }
        let after = try await page.int("return Math.round(window.scrollY);")
        #expect(abs(after - before) <= 2, "clause 1.4: expected scroll \(before) kept while typing, got \(after)")
    }

    // MARK: 3.2 - 3.4

    private let runningPage = """
    <!doctype html><html><body><div id="d"></div><p>Hello</p><script>document.getElementById('d').textContent = 'Hello';</script></body></html>
    """

    // clear-clause: html-pages#3.2
    @Test("html-pages#3.2: with scripts running the page is left as its scripts make it, and cannot be edited")
    func runningPageNotEditable() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load(runningPage, editable: false)
        let shown = try await page.pageString("return document.getElementById('d').textContent;")
        #expect(shown == "Hello", "clause 3.2: expected the script's text \"Hello\", got \(shown.debugDescription)")
        let scripts = try await page.int("return document.querySelectorAll('script').length;")
        #expect(scripts == 1, "clause 3.2: expected the script left in place, got \(scripts)")
        let editable = try await page.bool("return document.designMode === 'on' || document.body.isContentEditable;")
        #expect(!editable, "clause 3.2: expected the page not editable while scripts run")
        _ = try await page.run("const n = document.querySelector('p').firstChild; const r = document.createRange(); r.setStart(n, 5); r.collapse(true); getSelection().removeAllRanges(); getSelection().addRange(r); document.execCommand('insertText', false, 'zzz');")
        _ = try await page.run("window.editorCommand('bold', '');")
        let text = try await page.string("return document.querySelector('p').textContent;")
        #expect(text == "Hello", "clause 3.2: expected typing and formatting to do nothing, page shows \(text.debugDescription)")
        let writes = await page.writes(during: .milliseconds(400))
        #expect(writes.isEmpty, "clause 3.2: expected no write, got \(writes.count)")
    }

    // clear-clause: html-pages#3.4
    @Test("html-pages#3.4: whatever a running script does to the page is never written back")
    func runningScriptChangesNotWritten() async throws {
        let source = "<!doctype html><html><body><p>x</p><script>document.body.appendChild(document.createElement('hr')); setInterval(() => { document.body.appendChild(document.createElement('div')); }, 20);</script></body></html>"
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load(source, editable: false)
        let writes = await page.writes(during: .milliseconds(600))
        #expect(writes.isEmpty, "clause 3.4: expected no write, got \(writes.count): \(writes.first.map { String($0.prefix(200)).debugDescription } ?? "")")
        _ = try await page.run("document.body.dispatchEvent(new Event('input', {bubbles: true})); document.body.appendChild(document.createTextNode('q'));")
        let more = await page.writes(during: .milliseconds(400))
        #expect(more.isEmpty, "clause 3.4: expected no write after input events either, got \(more.count)")
    }

    private func decodeFind(_ json: String) -> FindResult? {
        try? JSONDecoder().decode(FindResult.self, from: Data(json.utf8))
    }

    // clear-clause: html-pages#3.4
    @Test("html-pages#3.4: find works while scripts run")
    func findWhileRunning() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load(runningPage, editable: false)
        let json = try await page.string("return window.findSearch({query: 'hello', isRegex: false, matchCase: false, mode: 'contains'});")
        let result = decodeFind(json)
        #expect(result?.count == 2, "clause 3.4: expected 2 matches of \"hello\" (div and paragraph), got \(json)")
        _ = try await page.run("window.findSearch(null);")
    }

    // clear-clause: html-pages#3.4
    @Test("html-pages#3.4: linked scrolling functions exist and report a line while scripts run")
    func scrollWhileRunning() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        var tall = "<!doctype html><html><body>"
        for i in 0..<150 { tall += "<p>line \(i)</p>\n" }
        try await page.load(tall + "</body></html>", editable: false)
        let type = try await page.string("return typeof window.currentLine + ',' + typeof window.scrollToLine;")
        #expect(type == "function,function", "clause 3.4: expected the scrolling functions, got \(type)")
        let line = try await page.run("return window.currentLine();") as? NSNumber
        #expect(line != nil, "clause 3.4: expected currentLine() to give a Number")
    }

    // clear-clause: html-pages#3.4
    @Test("html-pages#3.4: scrolling the running page posts a scroll message with a Number",
          .disabled("BACKLOG: needs a key, visible window (the page reports scrolls from an animation frame)"))
    func scrollMessageWhileRunning() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        var tall = "<!doctype html><html><body>"
        for i in 0..<150 { tall += "<p>line \(i)</p>\n" }
        try await page.load(tall + "</body></html>", editable: false)
        _ = try await page.run("window.scrollTo(0, 800);")
        let message = await page.nextMessage(named: RenderedScrollScriptAPI.scrollMessage)
        #expect(message is NSNumber, "clause 3.4: expected a scroll message with a Number, got \(String(describing: message))")
    }

    // clear-clause: html-pages#3.4
    @Test("html-pages#3.4: find and scrolling also work on the editable page")
    func findAndScrollWhileEditing() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load("<p>one two</p><p>two</p>")
        let json = try await page.string("return window.findSearch({query: 'two', isRegex: false, matchCase: true, mode: 'wholeWord'});")
        #expect(decodeFind(json)?.count == 2, "find: expected 2 whole-word matches, got \(json)")
        _ = try await page.run("window.findSearch(null);")
        let line = try await page.run("return window.currentLine();") as? NSNumber
        #expect(line != nil, "scroll: expected currentLine() to give a Number")
    }
}

