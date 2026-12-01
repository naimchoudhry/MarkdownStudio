import Foundation
import Testing
import SyntaxColouring
import SyntaxColouringContract

let tokenizer: any SyntaxTokenizing = SyntaxColouringUnit.makeTokenizer()

/// The tokens of `code` in `language`, from the Swift-side tokenizer.
func toks(_ code: String, _ language: String) async -> [SyntaxToken] {
    await tokenizer.tokens(in: code, language: language)
}

/// The tokens a list of `(text, kind)` items stands for: each text is found after the end of the previous one.
func spans(_ code: String, _ items: [(String, SyntaxTokenKind)], file: StaticString = #file, line: UInt = #line) -> [SyntaxToken] {
    let ns = code as NSString
    var from = 0
    var out: [SyntaxToken] = []
    for (text, kind) in items {
        let r = ns.range(of: text, options: [], range: NSRange(location: from, length: ns.length - from))
        precondition(r.location != NSNotFound, "test bug: \(text.debugDescription) not found in \(code.debugDescription)")
        out.append(SyntaxToken(range: r, kind: kind))
        from = r.location + r.length
    }
    return out
}

func describe(_ tokens: [SyntaxToken], in code: String) -> String {
    let ns = code as NSString
    return tokens.map { "\($0.kind) \(ns.substring(with: $0.range).debugDescription)@\($0.range.location)" }.joined(separator: ", ")
}

/// Asserts the tokens of `code` are exactly `items`.
func expectExactly(_ clause: String, _ code: String, _ language: String, _ items: [(String, SyntaxTokenKind)],
                   sourceLocation: SourceLocation = #_sourceLocation) async {
    let got = await toks(code, language)
    let want = spans(code, items)
    #expect(got == want, "clause \(clause): expected [\(describe(want, in: code))] for \(code.debugDescription) as \(language), got [\(describe(got, in: code))]", sourceLocation: sourceLocation)
}

/// Asserts each of `items` is among the tokens of `code`.
func expectIncludes(_ clause: String, _ code: String, _ language: String, _ items: [(String, SyntaxTokenKind)],
                    sourceLocation: SourceLocation = #_sourceLocation) async {
    let got = await toks(code, language)
    for t in spans(code, items) {
        #expect(got.contains(t), "clause \(clause): expected \(describe([t], in: code)) among [\(describe(got, in: code))] for \(code.debugDescription) as \(language)", sourceLocation: sourceLocation)
    }
}

/// The kind of the token covering UTF-16 offset `index`, if any.
func kind(at index: Int, in tokens: [SyntaxToken]) -> SyntaxTokenKind? {
    tokens.first { index >= $0.range.location && index < $0.range.location + $0.range.length }?.kind
}

/// Asserts the checks of 1.3 for any tokens of `code`.
func tokensAreWellFormed(_ tokens: [SyntaxToken], in code: String) -> String? {
    let n = code.utf16.count
    var end = 0
    for t in tokens {
        if t.range.length < 1 { return "token \(t) is empty" }
        if t.range.location < end { return "token \(t) overlaps or is out of order (previous ended at \(end))" }
        if t.range.location + t.range.length > n { return "token \(t) reaches past the end \(n)" }
        end = t.range.location + t.range.length
    }
    return nil
}
