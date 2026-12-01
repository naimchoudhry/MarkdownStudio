import Foundation
import JavaScriptCore
import Testing
import SyntaxColouring
import SyntaxColouringContract

private let fragments = ["let ", "func ", "class ", "def ", "\"", "'", "`", "//", "/*", "*/", "\n", "(", ")", "{", "}", "[", "]", "#", "@", "$", "<", ">", "<!--", "-->",
                         "0x1F", "1e5", "é", "😀", " ", ":", "-", "+", "&amp;", "\"\"\"", "Foo", "FOO", "true", "SELECT ", "---", "@@ ", "#include", "|", ";", "x", "ls ", "interface "]

/// A JavaScript context with the tokenizer script loaded, the way the rendered page loads it.
@MainActor
private func makeContext() -> JSContext {
    let context = JSContext()!
    var failure: String?
    context.exceptionHandler = { _, e in failure = e?.toString() }
    context.evaluateScript("var window = this; var self = this; var globalThis_ = this;")
    context.evaluateScript(SyntaxColouringUnit.tokenizerScriptSource)
    if let failure { Issue.record("the tokenizer script failed to load: \(failure)") }
    return context
}

private func jsString(_ s: String) -> String {
    let data = try! JSONSerialization.data(withJSONObject: [s])
    let text = String(decoding: data, as: UTF8.self)
    return String(text.dropFirst().dropLast())
}

/// The tokens the script gives, as the rendered page would draw them.
@MainActor
private func scriptTokens(_ context: JSContext, _ code: String, _ language: String) -> [SyntaxToken] {
    let result = context.evaluateScript("""
    (function () {
      var d = Syntax.language(\(jsString(language)));
      if (!d) return [];
      return Syntax.tokenize(\(jsString(code)), d).map(function (t) { return [t.start, t.end, t.type]; });
    })()
    """)
    guard let rows = result?.toArray() as? [[Any]] else { return [] }
    return rows.compactMap { row in
        guard row.count == 3, let s = (row[0] as? NSNumber)?.intValue, let e = (row[1] as? NSNumber)?.intValue, let k = row[2] as? String,
              let kind = SyntaxTokenKind(rawValue: k) else { return nil }
        return SyntaxToken(range: NSRange(location: s, length: e - s), kind: kind)
    }
}

// clear-clause: syntax-colouring#1.9
@Test("syntax-colouring#1.9: the order of Syntax.TYPES is the order of SyntaxTokenKind.allCases")
func typesOrder() {
    let context = makeContext()
    let types = context.evaluateScript("Syntax.TYPES")?.toArray() as? [String]
    #expect(types == SyntaxTokenKind.allCases.map(\.rawValue), "clause 1.9: expected \(SyntaxTokenKind.allCases.map(\.rawValue)), got \(String(describing: types))")
}

// clear-clause: syntax-colouring#1.9
@Test("syntax-colouring#1.9: the script defines the global the contract names, with language, tokenize and TYPES")
func scriptAPIShape() {
    let context = makeContext()
    #expect(SyntaxScriptAPI.global == "Syntax" && SyntaxScriptAPI.language == "Syntax.language" && SyntaxScriptAPI.tokenize == "Syntax.tokenize" && SyntaxScriptAPI.types == "Syntax.TYPES",
            "clause 1.9: expected the API names of the contract")
    for member in ["typeof Syntax.language", "typeof Syntax.tokenize"] {
        #expect(context.evaluateScript(member)?.toString() == "function", "clause 1.9: expected \(member) to be a function")
    }
    #expect(context.evaluateScript("Array.isArray(Syntax.TYPES)")?.toBool() == true, "clause 1.9: expected Syntax.TYPES to be an array")
    #expect(SyntaxScriptAPI.highlightNamePrefix == "syntax-", "clause 1.9: expected the highlight prefix syntax-")
}

// clear-clause: syntax-colouring#1.9
@Test("syntax-colouring#1.9: Syntax.language is null for unknown names and the script gives them no tokens, as the Swift side does")
func scriptUnknownLanguages() {
    let context = makeContext()
    for name in ["brainfuck", "", "constructor", "__proto__", "toString"] {
        let isNull = context.evaluateScript("Syntax.language(\(jsString(name))) === null")?.toBool()
        #expect(isNull == true, "clause 1.9: expected Syntax.language(\(name.debugDescription)) to be null")
    }
    for name in ["swift", " PY ", "TS", "c++"] {
        let known = context.evaluateScript("Syntax.language(\(jsString(name))) !== null")?.toBool()
        #expect(known == true, "clause 1.9: expected Syntax.language(\(name.debugDescription)) to be known")
    }
}

// clear-clause: syntax-colouring#1.9
@Test("syntax-colouring#1.9: the examples of this spec give the same tokens from the script and from the Swift side")
func sameTokensOnExamples() async {
    let context = makeContext()
    let cases: [(String, String)] = [
        ("let x = \"é😀\"", "swift"), ("func load() { return URL(string: s) }", "swift"), ("interface Foo { x: string }", "ts"), ("interface Foo { x: string }", "javascript"),
        ("{\"a\": [1, -2.5e3, true, null], \"b\": \"x\"}", "json"), ("ls -la | grep foo\n$ echo hi # note", "shell"), ("type id int\nfunc String() string", "go"),
        ("println!(\"hi\")", "rust"), ("#add { color: #fff }", "css"), ("--- a\n+++ b\n@@ -1 +1 @@\n-old\n+new", "diff"),
        ("SELECT name FROM users WHERE \"id\" = 1", "sql"), ("<!DOCTYPE html><a href=\"x\">&amp;</a>", "html"), ("class point:\n    @property\n    def f(self): return 'x'", "python"),
    ]
    for (code, language) in cases {
        let swiftSide = await toks(code, language)
        #expect(!swiftSide.isEmpty, "test set-up: expected tokens for \(code.debugDescription)")
        let scriptSide = scriptTokens(context, code, language)
        #expect(swiftSide == scriptSide, "clause 1.9: expected the script to give [\(describe(swiftSide, in: code))] for \(code.debugDescription) as \(language), got [\(describe(scriptSide, in: code))]")
    }
}

// clear-clause: syntax-colouring#1.9
@Test("syntax-colouring#1.9: fuzz: 25 random texts in each language give identical tokens from the script and from the Swift side")
func sameTokensOnRandomText() async {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    let context = makeContext()
    for language in SyntaxLanguage.allCases.map(\.rawValue) + ["ts", "bash", "scss"] {
        for _ in 0..<25 {
            let n = Int.random(in: 0...30, using: &rng)
            let code = (0..<n).map { _ in fragments.randomElement(using: &rng)! }.joined()
            let a = await toks(code, language)
            let b = scriptTokens(context, code, language)
            #expect(a == b, "clause 1.9: expected the script and the Swift side to agree for \(code.debugDescription) as \(language): [\(describe(a, in: code))] vs [\(describe(b, in: code))] (CLEAR_SEED=\(seed))")
        }
    }
}

// clear-clause: syntax-colouring#1.9
@Test("syntax-colouring#1.9: a Swift snippet gets the same colours in a source pane and in a code block (the same colour table keys)")
func sameKindsAreColouredTheSame() async {
    let code = "let a = 1 // c"
    let swiftSide = await toks(code, "swift")
    let scriptSide = scriptTokens(makeContext(), code, "swift")
    #expect(swiftSide.map(\.kind).map { SyntaxColourTable.colours[$0] } == scriptSide.map(\.kind).map { SyntaxColourTable.colours[$0] },
            "clause 1.9: expected the same colours for the same characters")
}
