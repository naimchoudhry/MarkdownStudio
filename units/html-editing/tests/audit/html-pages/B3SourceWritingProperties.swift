import Foundation
import Testing
import HTMLEditingContract
import HTMLEditing

// Property tests over generated pages: the data-integrity heart of html-pages Requirement 2. Each case loads a
// generated source, makes one edit by script and checks the source written back against an oracle written from
// the clause. The seed comes from CLEAR_SEED and is printed in every failure message.

private let b3Cases = 100

@MainActor
@Suite("HTMLEditingAudit html-pages Requirement 2 properties")
struct B3SourceWritingProperties {

    private func isTypeable(_ t: B3TextNode) -> Bool {
        guard let last = t.decoded.unicodeScalars.last else { return false }
        // WebKit's smart quotes turn a typed `"` into a curly one, and text typed at the end of a link lands outside it.
        if t.decoded.contains("\"") || t.parent?.name == "a" { return false }
        return !CharacterSet.whitespacesAndNewlines.contains(last) && last != "\u{a0}"
    }

    private func failureLimit(_ failures: inout Int, _ body: () -> Void) {
        failures += 1
        if failures <= 3 { body() }
    }

    // clear-clause: html-pages#2.2, html-pages#2.4, html-pages#2.8
    @Test("html-pages#2.2: editing a text node changes only that text node's bytes (generated pages)")
    func textEditChangesOnlyThatNode() async throws {
        var rng = B3Rng.fromEnvironment(salt: 1)
        var generator = B3PageGenerator(rng: rng)
        let seed = rng.seed
        let page = B3Page()
        defer { page.tearDown() }
        var failures = 0
        for caseNumber in 0..<b3Cases {
            let model = generator.fullPage()
            guard !model.texts.isEmpty else { continue }
            let index = generator.rng.int(0...(model.texts.count - 1))
            let node = model.texts[index]
            let suffix = generator.rng.pick(["!", " &", "<x>", "\u{a0}z", " more"])
            let newText = node.decoded + suffix
            try await page.load(model.source)
            try await B3JS.setText(page, node: index, to: newText)
            let result = await page.nextSource()
            let expected = B3Oracle.sourceAfterText(model, node: index, newDecoded: newText)
            if result != expected {
                failureLimit(&failures) {
                    #expect(result == expected, "clause 2.2/2.4: seed \(seed) case \(caseNumber) text \(index): expected \(b3Show(expected)), got \(b3Show(result)); source \(model.source.debugDescription)")
                }
                continue
            }
            if let missing = B3Oracle.firstScriptMissing(model, in: result ?? "") {
                failureLimit(&failures) { Issue.record("clause 2.8: seed \(seed) case \(caseNumber): script \(missing.debugDescription) not kept") }
            }
        }
        #expect(failures == 0, "clause 2.2: \(failures) of \(b3Cases) cases failed (seed \(seed))")
        _ = rng.next()
    }

    // clear-clause: html-pages#2.2, html-pages#2.4
    @Test("html-pages#2.4: typing at the end of a text node writes that node anew (generated pages)")
    func typedTextEdit() async throws {
        var rng = B3Rng.fromEnvironment(salt: 2)
        var generator = B3PageGenerator(rng: rng)
        let seed = rng.seed
        let page = B3Page()
        defer { page.tearDown() }
        var failures = 0
        for caseNumber in 0..<60 {
            let model = generator.fullPage()
            // Smart quotes also rewrite a quote that precedes the typed text, in a neighbouring element, so typed
            // edits only run on pages whose text has no quote at all.
            if model.texts.contains(where: { $0.decoded.contains("\"") || $0.decoded.contains("'") }) { continue }
            let candidates = model.texts.indices.filter { isTypeable(model.texts[$0]) }
            guard !candidates.isEmpty else { continue }
            let index = candidates[generator.rng.int(0...(candidates.count - 1))]
            try await page.load(model.source)
            try await B3JS.type(page, at: index, text: "!")
            let result = await page.nextSource()
            let expected = B3Oracle.sourceAfterText(model, node: index, newDecoded: model.texts[index].decoded + "!")
            if result != expected {
                failureLimit(&failures) {
                    #expect(result == expected, "clause 2.4: seed \(seed) case \(caseNumber) text \(index): expected \(b3Show(expected)), got \(b3Show(result)); source \(model.source.debugDescription)")
                }
            }
        }
        #expect(failures == 0, "clause 2.4: \(failures) cases failed (seed \(seed))")
        _ = rng.next()
    }

    // clear-clause: html-pages#2.5, html-pages#2.2
    @Test("html-pages#2.5: changing an attribute rewrites only that element's start tag (generated pages)")
    func attributeEditChangesOnlyStartTag() async throws {
        var rng = B3Rng.fromEnvironment(salt: 3)
        var generator = B3PageGenerator(rng: rng)
        let seed = rng.seed
        let page = B3Page()
        defer { page.tearDown() }
        var failures = 0
        let values = ["v", "a&b", "say \"hi\"", "x\u{a0}y", "<tag>", "it's", "two words"]
        for caseNumber in 0..<b3Cases {
            let model = generator.fullPage()
            guard !model.elements.isEmpty else { continue }
            let index = generator.rng.int(0...(model.elements.count - 1))
            let element = model.elements[index]
            var name = "data-b3"
            if let existing = element.attrs.first, generator.rng.chance(40) { name = existing.name }
            let current = element.attrs.first(where: { $0.name == name })?.decoded
            let candidates = values.filter { $0 != current }
            let value = candidates[generator.rng.int(0...(candidates.count - 1))]
            try await page.load(model.source)
            try await B3JS.setAttribute(page, element: index, name: name, value: value)
            let result = await page.nextSource()
            let expected = B3Oracle.sourceAfterAttribute(model, element: index, name: name, value: value)
            if result != expected {
                failureLimit(&failures) {
                    #expect(result == expected, "clause 2.5: seed \(seed) case \(caseNumber) element \(index) <\(element.name)> \(name)=\(value.debugDescription): expected \(b3Show(expected)), got \(b3Show(result)); source \(model.source.debugDescription)")
                }
            }
        }
        #expect(failures == 0, "clause 2.5: \(failures) cases failed (seed \(seed))")
        _ = rng.next()
    }

    private func eligible(_ model: B3Source, allowContainingScript: Bool = false) -> [Int] {
        model.elements.indices.filter { i in
            let e = model.elements[i]
            guard ["p", "div", "ul", "h2", "blockquote"].contains(e.name), !e.omitEnd else { return false }
            guard e.parent == nil || ["body", "div"].contains(e.parent!.name) else { return false }
            if !allowContainingScript, model.raws.contains(where: { $0.kind == .script && e.whole.contains($0.range.lowerBound) }) { return false }
            return true
        }
    }

    // clear-clause: html-pages#2.2, html-pages#2.3, html-pages#2.8
    @Test("html-pages#2.3: removing a block keeps every other child, comment and script as written (generated pages)")
    func removeKeepsOthers() async throws {
        var rng = B3Rng.fromEnvironment(salt: 4)
        var generator = B3PageGenerator(rng: rng)
        let seed = rng.seed
        let page = B3Page()
        defer { page.tearDown() }
        var failures = 0
        for caseNumber in 0..<b3Cases {
            let model = generator.rng.chance(75) ? generator.fullPage() : generator.fragment()
            let choices = eligible(model)
            guard !choices.isEmpty else { continue }
            let index = choices[generator.rng.int(0...(choices.count - 1))]
            let removed = model.elements[index]
            try await page.load(model.source)
            try await B3JS.remove(page, element: index)
            let result = await page.nextSource()
            guard let result else {
                failureLimit(&failures) { Issue.record("clause 2.2: seed \(seed) case \(caseNumber): nothing written after removing element \(index); source \(model.source.debugDescription)") }
                continue
            }
            let body = model.bodyContent
            let expectedBody = B3Source.slice(model.source, body.lowerBound..<removed.whole.lowerBound)
                + B3Source.slice(model.source, removed.whole.upperBound..<body.upperBound)
            var problem = B3Oracle.checkStructuralEdit(page: model, result: result, expectedBody: expectedBody,
                                                       touched: removed.whole, ancestorsOfEdit: B3Oracle.ancestors(of: removed))
            if problem == nil, let missing = B3Oracle.firstScriptMissing(model, in: result) { problem = "script not kept: \(missing.debugDescription)" }
            if let problem {
                failureLimit(&failures) { Issue.record("clause 2.2/2.3/2.8: seed \(seed) case \(caseNumber) removing element \(index) <\(removed.name)>: \(problem); result \(result.debugDescription); source \(model.source.debugDescription)") }
            }
        }
        #expect(failures == 0, "clause 2.3: \(failures) cases failed (seed \(seed))")
        _ = rng.next()
    }

    // clear-clause: html-pages#2.3, html-pages#2.8
    @Test("html-pages#2.3: a new paragraph goes on its own line, indented like the block before it (generated pages)")
    func addKeepsOthersAndIndents() async throws {
        var rng = B3Rng.fromEnvironment(salt: 5)
        var generator = B3PageGenerator(rng: rng)
        let seed = rng.seed
        let page = B3Page()
        defer { page.tearDown() }
        var failures = 0
        for caseNumber in 0..<b3Cases {
            let model = generator.rng.chance(75) ? generator.fullPage() : generator.fragment()
            let choices = eligible(model, allowContainingScript: true)
            guard !choices.isEmpty else { continue }
            let index = choices[generator.rng.int(0...(choices.count - 1))]
            let anchor = model.elements[index]
            try await page.load(model.source)
            try await B3JS.addAfter(page, element: index, tag: "p", text: "NEW")
            let result = await page.nextSource()
            guard let result else {
                failureLimit(&failures) { Issue.record("clause 2.3: seed \(seed) case \(caseNumber): nothing written after adding after element \(index); source \(model.source.debugDescription)") }
                continue
            }
            let body = model.bodyContent
            let expectedBody = B3Source.slice(model.source, body.lowerBound..<anchor.whole.upperBound) + "\n<p>NEW</p>"
                + B3Source.slice(model.source, anchor.whole.upperBound..<body.upperBound)
            var problem = B3Oracle.checkStructuralEdit(page: model, result: result, expectedBody: expectedBody,
                                                       touched: anchor.whole.upperBound..<anchor.whole.upperBound,
                                                       ancestorsOfEdit: B3Oracle.ancestors(of: anchor))
            if problem == nil, let missing = B3Oracle.firstScriptMissing(model, in: result) { problem = "script not kept: \(missing.debugDescription)" }
            if problem == nil {
                let before = B3Source.prefix(model.source, to: anchor.whole.lowerBound)
                let lineStart = before.lastIndex(of: "\n").map { before.index(after: $0) } ?? before.startIndex
                let indent = String(before[lineStart...])
                if indent.allSatisfy({ $0 == " " || $0 == "\t" }) {
                    let want = model.slice(anchor.whole) + "\n" + indent + "<p>NEW</p>"
                    if !result.contains(want) { problem = "new block not on its own line indented like the block before it: wanted \(want.debugDescription)" }
                }
            }
            if let problem {
                failureLimit(&failures) { Issue.record("clause 2.3/2.8: seed \(seed) case \(caseNumber) adding after element \(index) <\(anchor.name)>: \(problem); result \(result.debugDescription); source \(model.source.debugDescription)") }
            }
        }
        #expect(failures == 0, "clause 2.3: \(failures) cases failed (seed \(seed))")
        _ = rng.next()
    }

    // clear-clause: html-pages#2.6, html-pages#2.4
    @Test("html-pages#2.6: sources with omitted tags keep them omitted and gain no html, head, body or tbody (generated fragments)")
    func fragmentsKeepOmittedTags() async throws {
        var rng = B3Rng.fromEnvironment(salt: 6)
        var generator = B3PageGenerator(rng: rng)
        let seed = rng.seed
        let page = B3Page()
        defer { page.tearDown() }
        var failures = 0
        for caseNumber in 0..<b3Cases {
            let model = generator.fragment()
            guard !model.texts.isEmpty else { continue }
            let index = generator.rng.int(0...(model.texts.count - 1))
            let newText = model.texts[index].decoded + generator.rng.pick(["!", " &", "<"])
            try await page.load(model.source)
            try await B3JS.setText(page, node: index, to: newText)
            let result = await page.nextSource()
            let expected = B3Oracle.sourceAfterText(model, node: index, newDecoded: newText)
            if result != expected {
                failureLimit(&failures) {
                    #expect(result == expected, "clause 2.6: seed \(seed) case \(caseNumber) text \(index): expected \(b3Show(expected)), got \(b3Show(result)); source \(model.source.debugDescription)")
                }
            }
            for tag in ["<html", "<head", "<body", "<tbody", "<colgroup"] where result?.contains(tag) == true {
                failureLimit(&failures) { Issue.record("clause 2.6: seed \(seed) case \(caseNumber): \(tag) added in \(b3Show(result))") }
            }
        }
        #expect(failures == 0, "clause 2.6: \(failures) cases failed (seed \(seed))")
        _ = rng.next()
    }

    // clear-clause: html-pages#2.8
    @Test("html-pages#2.8: scripts and untouched comments survive any mix of edits byte for byte (generated pages)")
    func scriptsSurviveEditSequences() async throws {
        var rng = B3Rng.fromEnvironment(salt: 7)
        var generator = B3PageGenerator(rng: rng)
        let seed = rng.seed
        let page = B3Page()
        defer { page.tearDown() }
        var failures = 0
        for caseNumber in 0..<b3Cases {
            let model = generator.fullPage()
            guard !model.texts.isEmpty, !model.elements.isEmpty else { continue }
            try await page.load(model.source)
            var did: [String] = []
            if generator.rng.chance(70) {
                let i = generator.rng.int(0...(model.texts.count - 1))
                try await B3JS.setText(page, node: i, to: model.texts[i].decoded + "?")
                did.append("text \(i)")
            }
            if generator.rng.chance(60) {
                let i = generator.rng.int(0...(model.elements.count - 1))
                try await B3JS.setAttribute(page, element: i, name: "data-b3", value: "1")
                did.append("attr \(i)")
            }
            let blocks = eligible(model, allowContainingScript: true)
            if generator.rng.chance(60), !blocks.isEmpty {
                let i = blocks[generator.rng.int(0...(blocks.count - 1))]
                try await B3JS.addAfter(page, element: i, tag: "p", text: "NEW")
                did.append("add \(i)")
            }
            if did.isEmpty { continue }
            let result = await page.nextSource()
            guard let result else {
                failureLimit(&failures) { Issue.record("clause 2.8: seed \(seed) case \(caseNumber): nothing written after \(did)") }
                continue
            }
            if let missing = B3Oracle.firstScriptMissing(model, in: result) {
                failureLimit(&failures) { Issue.record("clause 2.8: seed \(seed) case \(caseNumber) after \(did): script \(missing.debugDescription) changed, moved or dropped; result \(result.debugDescription)") }
            }
            if !result.hasPrefix(B3Source.prefix(model.source, to: model.bodyContent.lowerBound)) {
                failureLimit(&failures) { Issue.record("clause 2.2: seed \(seed) case \(caseNumber) after \(did): bytes before the body changed; result \(result.debugDescription)") }
            }
            if !result.hasSuffix(B3Source.slice(model.source, from: model.bodyContent.upperBound)) {
                failureLimit(&failures) { Issue.record("clause 2.2: seed \(seed) case \(caseNumber) after \(did): bytes after the body changed; result \(result.debugDescription)") }
            }
        }
        #expect(failures == 0, "clause 2.8: \(failures) cases failed (seed \(seed))")
        _ = rng.next()
    }

    // clear-clause: html-pages#2.1, html-pages#2.9
    @Test("html-pages#2.1: replacing a text node by an identical one never writes (generated pages)")
    func identicalEditWritesNothing() async throws {
        var rng = B3Rng.fromEnvironment(salt: 8)
        var generator = B3PageGenerator(rng: rng)
        let seed = rng.seed
        let page = B3Page()
        defer { page.tearDown() }
        var failures = 0
        for caseNumber in 0..<30 {
            let model = generator.fullPage()
            let canonical = model.texts.indices.filter { model.texts[$0].raw == B3Oracle.escapeText(model.texts[$0].decoded) }
            guard !canonical.isEmpty else { continue }
            let i = canonical[generator.rng.int(0...(canonical.count - 1))]
            try await page.load(model.source)
            try await B3JS.setText(page, node: i, to: model.texts[i].decoded)
            let writes = await page.writes(during: .milliseconds(300))
            if let first = writes.first {
                failureLimit(&failures) { Issue.record("clause 2.1: seed \(seed) case \(caseNumber): wrote \(first.debugDescription) for an unchanged source \(model.source.debugDescription)") }
            }
        }
        #expect(failures == 0, "clause 2.1: \(failures) cases failed (seed \(seed))")
        _ = rng.next()
    }
}
