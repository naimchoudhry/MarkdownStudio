import Foundation
import Testing
import SyntaxColouring
import SyntaxColouringContract

// clear-clause: syntax-colouring#2.1
@Test("syntax-colouring#2.1: every kind has the Xcode default light and dark colour of the table")
func colourTableValues() {
    let expected: [SyntaxTokenKind: (UInt32, UInt32)] = [
        .keyword: (0x9B2393, 0xFF7AB2), .literal: (0x9B2393, 0xFF7AB2),
        .string: (0xC41A16, 0xFF8170),
        .comment: (0x5D6C79, 0x7F8C98),
        .number: (0x1C00CF, 0xD9C97C),
        .type: (0x0B4F79, 0x5DD8FF),
        .function: (0x326D74, 0x67B7A4),
        .attribute: (0x815F03, 0xCC9768),
        .preprocessor: (0x643820, 0xFD8F3F),
        .property: (0x3900A0, 0xA167E6), .variable: (0x3900A0, 0xA167E6),
        .inserted: (0x1A7F37, 0x3FB950),
        .deleted: (0xCF222E, 0xF85149),
    ]
    #expect(Set(SyntaxColourTable.colours.keys) == Set(SyntaxTokenKind.allCases), "clause 2.1: expected a colour for every kind, got \(SyntaxColourTable.colours.keys.map(\.rawValue))")
    for (kind, (light, dark)) in expected {
        let c = SyntaxColourTable.colours[kind]
        #expect(c == SyntaxColour(light: light, dark: dark), "clause 2.1: expected \(kind) = light \(String(light, radix: 16)), dark \(String(dark, radix: 16)), got \(String(describing: c))")
    }
}

// clear-clause: syntax-colouring#2.1
@Test("syntax-colouring#2.1: a Swift `let` is #9B2393 in light mode, and tokenizes as a keyword")
func swiftLetColour() async {
    let got = await toks("let x", "swift")
    let colour = got.first.flatMap { SyntaxColourTable.colours[$0.kind] }
    #expect(got.first?.kind == .keyword && colour?.light == 0x9B2393, "clause 2.1: expected `let` as a keyword in #9B2393, got \(String(describing: colour))")
}

// clear-clause: syntax-colouring#2.1
@Test("syntax-colouring#2.1: variable shares property's colour and literal shares keyword's")
func sharedColours() {
    #expect(SyntaxColourTable.colours[.variable] == SyntaxColourTable.colours[.property], "clause 2.1: expected variable = property")
    #expect(SyntaxColourTable.colours[.literal] == SyntaxColourTable.colours[.keyword], "clause 2.1: expected literal = keyword")
}

// clear-clause: syntax-colouring#2.1
@Test("syntax-colouring#2.1: the source pane and the rendered pane use one table: no colour is used by two unrelated kinds")
func colourTableIsOneTable() {
    var seen: [UInt32: [SyntaxTokenKind]] = [:]
    for (kind, colour) in SyntaxColourTable.colours { seen[colour.light, default: []].append(kind) }
    for (hex, kinds) in seen where kinds.count > 1 {
        let ok = Set(kinds) == [.keyword, .literal] || Set(kinds) == [.property, .variable]
        #expect(ok, "clause 2.1: expected light colour \(String(hex, radix: 16)) to be shared only by the documented pairs, got \(kinds)")
    }
}

// clear-clause: syntax-colouring#2.2
@Test("syntax-colouring#2.2: a coloured Swift file in dark mode shows `let` as #FF7AB2 (the dark half of the table; the pane's drawing is checked in source-pane)")
func darkLetColour() {
    #expect(SyntaxColourTable.colours[.keyword]?.dark == 0xFF7AB2, "clause 2.2: expected #FF7AB2 for keywords in dark mode, got \(String(describing: SyntaxColourTable.colours[.keyword]?.dark))")
}

// clear-clause: syntax-colouring#2.2
@Test("syntax-colouring#2.2: the rendered pane's colours follow the app's appearance", .disabled("BACKLOG: needs a UI scenario test (the rendered page and View ▸ Dark Mode; the source pane's part is in SourcePaneAudit)"))
func renderedAppearance() {}
