import Foundation
import Testing
import MarkdownFormatContract
import MarkdownFormat

// Regression evidence from the backward check: disguised javascript: addresses in raw HTML blocks, and the
// converter's internal placeholder form in code spans.

@MainActor
struct B1SecurityRegressionTests {
    /// Raw HTML block sources whose attribute value is a javascript: address once a browser has read it.
    static let disguised: [(name: String, source: String)] = [
        ("tab entity", "<div><a href=\"java&#9;script:alert(1)\">a</a></div>"),
        ("newline entity", "<div><a href=\"jav&#x0A;ascript:alert(1)\">a</a></div>"),
        ("carriage return entity", "<div><a href=\"jav&#13;ascript:alert(1)\">a</a></div>"),
        ("decimal letter entity", "<div><a href=\"&#106;avascript:alert(1)\">a</a></div>"),
        ("hex letter entity", "<div><a href=\"&#x6A;avascript:alert(1)\">a</a></div>"),
        ("colon entity", "<div><a href=\"javascript&colon;alert(1)\">a</a></div>"),
        ("colon numeric entity", "<div><a href=\"javascript&#58;alert(1)\">a</a></div>"),
        ("literal tab", "<div><a href=\"java\tscript:alert(1)\">a</a></div>"),
        ("literal newline", "<div><a href=\"java\nscript:alert(1)\">a</a></div>"),
        ("leading entity space and tab", "<div><a href=\"&#32;&#9;javascript:alert(1)\">a</a></div>"),
        ("leading control character", "<div><a href=\"&#1;javascript:alert(1)\">a</a></div>"),
        ("mixed case with tab", "<div><a href=\"JaVa&#9;ScRiPt:alert(1)\">a</a></div>"),
        ("src attribute", "<div><img src=\"java&#9;script:alert(1)\"></div>"),
        ("other attribute", "<div><a data-x=\"jav&#10;ascript:alert(1)\">a</a></div>"),
        ("single quotes", "<div><a href='java&#9;script:alert(1)'>a</a></div>"),
        ("unquoted", "<div><a href=jav&#x09;ascript:alert(1)>a</a></div>"),
    ]

    // clear-clause: web-content-safety#3.2, web-content-safety#3.4
    @Test("web-content-safety#3.2: javascript: addresses disguised with entities, tabs or newlines are removed, as read by the real page", .timeLimit(.minutes(2)))
    func disguisedAddressesRemoved() async throws {
        let h = try await B1Harness.shared()
        for (name, source) in Self.disguised {
            guard let raw = try await h.rawBlock(source) else {
                Issue.record("clause 3.2 (\(name)): no raw block for \(source.debugDescription)")
                continue
            }
            for element in raw.elements {
                for attribute in element.attributes {
                    // what a browser makes of the address: tabs and newlines inside are dropped, leading controls and spaces too
                    let stripped = String(attribute[1].unicodeScalars.filter { ![0x09, 0x0A, 0x0D].contains($0.value) })
                    let trimmed = stripped.unicodeScalars.drop { $0.value <= 0x20 }
                    let value = String(String.UnicodeScalarView(trimmed)).lowercased()
                    #expect(!value.hasPrefix("javascript:"), "clause 3.2 (\(name)): attribute \(attribute[0])=\(attribute[1].debugDescription) survives as a javascript: address in \(source.debugDescription); shown \(raw.shown.debugDescription)")
                }
            }
            // the source itself is kept (3.3)
            #expect(raw.source == source, "clause 3.3 (\(name)): data-raw expected \(source.debugDescription), got \(raw.source.debugDescription)")
        }
    }

    // clear-clause: web-content-safety#3.2
    @Test("web-content-safety#3.2: harmless addresses next to the disguised ones are kept")
    func harmlessAddressesKept() async throws {
        let h = try await B1Harness.shared()
        let raw = try await h.rawBlock("<div><a href=\"https://example.com/a&amp;b\" title=\"java script\">a</a></div>")
        let attributes = raw?.elements.dropFirst().first?.attributes ?? []
        #expect(attributes.contains { $0 == ["href", "https://example.com/a&b"] }, "clause 3.2: a normal href must stay, got \(attributes)")
        #expect(attributes.contains { $0 == ["title", "java script"] }, "clause 3.2: a title that only resembles the scheme must stay, got \(attributes)")
    }

    /// Runs `operation`, giving up after `seconds` (the page may be stuck).
    private func within(seconds: Double, _ operation: @escaping @MainActor () async throws -> String) async -> String? {
        var result: String?
        var finished = false
        Task { @MainActor in
            result = try? await operation()
            finished = true
        }
        let deadline = Date().addingTimeInterval(seconds)
        while !finished && Date() < deadline { try? await Task.sleep(for: .milliseconds(10)) }
        return finished ? result : nil
    }

    // clear-clause: markdown-conversion#1.5
    @Test("markdown-conversion#1.5: text that looks like the converter's internal placeholder finishes and is kept", .timeLimit(.minutes(3)))
    func placeholderFormText() async throws {
        let marker = "\u{1}0\u{2}"
        let inputs: [(String, String?)] = [
            ("`\(marker)`", "<p data-line=\"0\"><code>\(marker)</code></p>"),
            ("`\(marker)` and `x`", nil),
            ("`x` and `\(marker)`", nil),
            ("`a\(marker)b`", "<p data-line=\"0\"><code>a\(marker)b</code></p>"),
            ("``\(marker)``", "<p data-line=\"0\"><code>\(marker)</code></p>"),
            ("`\(marker)\(marker)`", "<p data-line=\"0\"><code>\(marker)\(marker)</code></p>"),
            ("`\u{1}1\u{2}`", "<p data-line=\"0\"><code>\u{1}1\u{2}</code></p>"),
            ("`\u{1}0\u{2}` `\u{1}1\u{2}`", nil),
            ("**`\(marker)`**", nil),
            ("[`\(marker)`](u)", nil),
            ("\(marker)", nil),
            ("`\u{1}0`", nil),
        ]
        for (markdown, expected) in inputs {
            let harness = try await B1Harness.makeFresh()
            let output = await within(seconds: 10) { try await harness.toHTML(markdown) }
            guard let output else {
                Issue.record("clause 1.5: toHTML(\(markdown.debugDescription)) did not finish within 10 seconds (or threw)")
                continue
            }
            if let expected {
                #expect(output == expected, "clause 1.5: toHTML(\(markdown.debugDescription)) expected \(expected.debugDescription), got \(output.debugDescription)")
            }
            let kept = markdown.contains("\u{1}1\u{2}") ? "\u{1}1\u{2}" : (markdown.contains(marker) ? marker : "\u{1}0")
            #expect(output.contains(kept), "clause 1.5: the text \(kept.debugDescription) was dropped from the output for \(markdown.debugDescription): \(output.debugDescription)")
        }
    }
}
