import Foundation
import Testing
import MarkdownFormatContract
import MarkdownFormat

// web-content-safety, Requirement 3 (raw HTML in Markdown), as the converter shows it.

@MainActor
struct B1WebContentSafetyConverterTests {
    static let removedWithContent = ["script", "iframe", "object", "style", "form"]
    static let removedVoid = ["embed", "link", "meta", "base"]

    private func randomCase(_ text: String, _ rng: inout B1SplitMix64) -> String {
        String(text.map { rng.b1Chance(50) ? Character($0.uppercased()) : $0 })
    }

    // clear-clause: web-content-safety#3.1
    @Test("web-content-safety#3.1: the clause's example")
    func removedElementsExample() async throws {
        let h = try await B1Harness.shared()
        let raw = try await h.rawBlock("<div><iframe src=x></iframe><form><input></form><style>p{}</style><a href=' JavaScript:x'>a</a><p onClick=x>p</p></div>")
        #expect(raw?.shown == "<div><a>a</a><p>p</p></div>", "clause 3.1: expected shown HTML <div><a>a</a><p>p</p></div>, got \(String(describing: raw?.shown))")
    }

    // clear-clause: web-content-safety#3.1
    @Test("web-content-safety#3.1: an img and a video from the web are kept, with their web addresses")
    func remoteMediaKept() async throws {
        let h = try await B1Harness.shared()
        let raw = try await h.rawBlock("<div><img src='https://example.com/a.png'><video src='https://example.com/v.mp4'></video></div>")
        #expect(raw?.shown == "<div><img src=\"https://example.com/a.png\"><video src=\"https://example.com/v.mp4\"></video></div>", "clause 3.1: expected the img and the video kept as written, got \(String(describing: raw?.shown))")
        let kept = (raw?.elements ?? []).map { "\($0.tag):\($0.attributes.map { $0.joined(separator: "=") }.joined(separator: ","))" }
        #expect(kept == ["div:", "img:src=https://example.com/a.png", "video:src=https://example.com/v.mp4"], "clause 3.1: expected the div, img and video with their src, got \(kept)")
        // nothing in the shown block stops them loading from the web: no removed element wraps them, no attribute is rewritten
        #expect(raw?.source == "<div><img src='https://example.com/a.png'><video src='https://example.com/v.mp4'></video></div>", "clause 3.3: the block's source must stay as written, got \(String(describing: raw?.source))")
    }

    // clear-clause: web-content-safety#3.1
    @Test("web-content-safety#3.1: property: script, iframe, object, embed, style, link, meta, base and form go, with their content", .timeLimit(.minutes(2)))
    func removedElementsProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        var sources: [String] = []
        for _ in 0..<150 {
            let withContent = rng.b1Chance(60)
            let tag = withContent ? rng.b1Pick(Self.removedWithContent) : rng.b1Pick(Self.removedVoid)
            let cased = randomCase(tag, &rng)
            let attrs = rng.b1Pick(["", " src=x", " href=\"u\"", " class=k"])
            let middle = withContent ? "<\(cased)\(attrs)>SECRET text</\(cased)>" : "<\(cased)\(attrs)>"
            let wrapper = rng.b1Pick(["div", "section", "details"])
            sources.append("<\(wrapper)>keepBefore \(middle)<p>keepAfter</p></\(wrapper)>")
        }
        for source in sources {
            guard let raw = try await h.rawBlock(source) else {
                Issue.record("clause 3.1 (seed \(seed)): no raw block for \(source.debugDescription)")
                continue
            }
            #expect(!raw.shown.contains("SECRET"), "clause 3.1 (seed \(seed)): content of a removed element is shown for \(source.debugDescription): \(raw.shown.debugDescription)")
            let tags = Set(raw.elements.map(\.tag))
            #expect(tags.isDisjoint(with: Set(Self.removedWithContent + Self.removedVoid)), "clause 3.1 (seed \(seed)): removed element kept for \(source.debugDescription): \(tags)")
            #expect(raw.shown.contains("keepBefore") && raw.shown.contains("keepAfter"), "clause 3.1 (seed \(seed)): other content was lost for \(source.debugDescription): \(raw.shown.debugDescription)")
        }
    }

    // clear-clause: web-content-safety#3.1
    @Test("web-content-safety#3.1: removed elements deep inside a block are removed too")
    func removedNested() async throws {
        let h = try await B1Harness.shared()
        let raw = try await h.rawBlock("<div><p><b><script>SECRET</script>keep</b></p><ul><li><iframe>SECRET2</iframe>ok</li></ul></div>")
        #expect(raw?.shown == "<div><p><b>keep</b></p><ul><li>ok</li></ul></div>", "clause 3.1: nested removed elements, got \(String(describing: raw?.shown))")
    }

    // clear-clause: web-content-safety#3.2
    @Test("web-content-safety#3.2: the clause's examples")
    func attributeExamples() async throws {
        let h = try await B1Harness.shared()
        let img = try await h.rawBlock("<img src=x onerror=alert(1)>")
        #expect(img?.shown == "<img src=\"x\">", "clause 3.2: expected <img src=\"x\">, got \(String(describing: img?.shown))")
        let link = try await h.rawBlock("<div><a href=' JavaScript:x'>a</a></div>")
        #expect(link?.shown == "<div><a>a</a></div>", "clause 3.2: expected <div><a>a</a></div>, got \(String(describing: link?.shown))")
        let handlers = try await h.rawBlock("<div onClick=x ONLOAD=y onmouseover=z title=t>h</div>")
        #expect(handlers?.shown == "<div title=\"t\">h</div>", "clause 3.2: expected the inner shown HTML to keep only title, got \(String(describing: handlers?.shown))")
    }

    // clear-clause: web-content-safety#3.2
    @Test("web-content-safety#3.2: property: no on* attribute and no javascript: value survives; other attributes do", .timeLimit(.minutes(2)))
    func attributesProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        var sources: [String] = []
        for _ in 0..<150 {
            var attrs: [String] = ["class=\"keep\"", "title=\"ok javascript is fine\"", "data-note=\"x javascript:y\""]
            for _ in 0..<rng.b1Int(1...3) {
                let name = randomCase("on" + rng.b1Pick(["click", "load", "error", "mouseover", "focus", "x"]), &rng)
                attrs.append("\(name)=\"alert(1)\"")
            }
            for _ in 0..<rng.b1Int(1...2) {
                let name = rng.b1Pick(["href", "src", "data-u", "title2", "action", "formaction"])
                let space = rng.b1Pick(["", " ", "\t", "\n", "  \t"])
                attrs.append("\(name)=\"\(space)\(randomCase("javascript:", &rng))alert(1)\"")
            }
            attrs.shuffle(using: &rng)
            let tag = rng.b1Pick(["div", "a", "p", "section", "span"])
            sources.append("<div><\(tag) \(attrs.joined(separator: " "))>t</\(tag)></div>")
        }
        for source in sources {
            guard let raw = try await h.rawBlock(source) else {
                Issue.record("clause 3.2 (seed \(seed)): no raw block for \(source.debugDescription)")
                continue
            }
            for element in raw.elements {
                for attribute in element.attributes {
                    let name = attribute[0], value = attribute[1]
                    #expect(!name.lowercased().hasPrefix("on"), "clause 3.2 (seed \(seed)): attribute \(name) survived in \(source.debugDescription)")
                    let trimmed = value.drop { $0.isWhitespace }
                    #expect(!trimmed.lowercased().hasPrefix("javascript:"), "clause 3.2 (seed \(seed)): attribute \(name)=\(value.debugDescription) survived in \(source.debugDescription)")
                }
            }
            // elements[0] is the wrapping <div>; elements[1] carries the attributes
            let names = raw.elements.dropFirst().first?.attributes.map { $0[0] } ?? []
            for kept in ["class", "title", "data-note"] {
                #expect(names.contains(kept), "clause 3.2 (seed \(seed)): harmless attribute \(kept) was removed from \(source.debugDescription)")
            }
        }
    }

    // clear-clause: web-content-safety#3.3
    @Test("web-content-safety#3.3: the source is unchanged in the document")
    func sourceUnchanged() async throws {
        let h = try await B1Harness.shared()
        let source = "<img src=x onerror=alert(1)>"
        let raw = try await h.rawBlock(source)
        #expect(raw?.source == source, "clause 3.3: data-raw expected \(source.debugDescription), got \(String(describing: raw?.source))")
        await h.rt(source + "\n", source + "\n", "3.3")
        // editing elsewhere writes the raw line back unchanged
        let doc = source + "\n\nedit me\n"
        let html = try await h.toHTML(doc)
        let edited = html.replacingOccurrences(of: ">edit me</p>", with: ">edited</p>")
        #expect(edited != html, "clause 3.3: the paragraph to edit was not found in \(html.debugDescription)")
        await h.md(edited, source + "\n\nedited\n", "3.3")
        let script = "<div onclick=\"x()\">hi<script>bad()</script></div>"
        await h.rt(script + "\n\ntext\n", script + "\n\ntext\n", "3.3")
    }
}
