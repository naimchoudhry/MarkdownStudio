import Foundation
import Testing
import SyntaxColouring
import SyntaxColouringContract

private let probes: [String: String] = [
    "swift": "let x = 1 // c",
    "python": "class A: pass # c",
    "javascript": "function f() { return \"s\" } // c",
    "json": "{\"a\": 1, \"b\": true}",
    "shell": "echo \"hi\" # c",
    "html": "<a href=\"x\">t</a>",
    "css": "a { color: red; } /* c */",
    "c": "int x = 1; // c",
    "cpp": "int x = 1; // c",
    "objc": "@\"s\" // c",
    "java": "class A { int x = 1; } // c",
    "kotlin": "fun f() {} // c",
    "csharp": "class A { } // c",
    "go": "func f() {} // c",
    "rust": "fn f() {} // c",
    "ruby": "def f; end # c",
    "sql": "SELECT 1 -- c",
    "yaml": "a: 1 # c",
    "diff": "+x\n-y",
]

private let aliases: [(canonical: String, aliases: [String])] = [
    ("swift", []),
    ("python", ["py", "python3"]),
    ("javascript", ["js", "jsx", "mjs", "cjs", "node"]),
    ("json", ["jsonc", "json5"]),
    ("shell", ["sh", "bash", "zsh", "console", "shell-session", "fish"]),
    ("html", ["xml", "svg", "plist", "xhtml", "vue"]),
    ("css", ["scss", "less", "sass"]),
    ("c", ["h"]),
    ("cpp", ["c++", "cc", "cxx", "hpp"]),
    ("objc", ["objective-c", "objectivec", "m", "mm"]),
    ("java", []),
    ("kotlin", ["kt", "kts"]),
    ("csharp", ["cs", "c#"]),
    ("go", ["golang"]),
    ("rust", ["rs"]),
    ("ruby", ["rb"]),
    ("sql", ["psql", "mysql", "sqlite"]),
    ("yaml", ["yml"]),
    ("diff", ["patch"]),
]

// clear-clause: syntax-colouring#1.1
@Test("syntax-colouring#1.1: every canonical language gives tokens, and every alias gives the same tokens as its language")
func aliasesGiveTheSameTokens() async {
    for (canonical, names) in aliases {
        let probe = probes[canonical]!
        let want = await toks(probe, canonical)
        #expect(!want.isEmpty, "clause 1.1: expected tokens for \(canonical) on \(probe.debugDescription), got none")
        for alias in names {
            let got = await toks(probe, alias)
            #expect(got == want, "clause 1.1: expected \(alias) to colour like \(canonical): [\(describe(want, in: probe))], got [\(describe(got, in: probe))]")
        }
    }
}

// clear-clause: syntax-colouring#1.1
@Test("syntax-colouring#1.1: the SyntaxLanguage cases are exactly the canonical languages and each is known")
func syntaxLanguageCases() async {
    #expect(Set(SyntaxLanguage.allCases.map(\.rawValue)) == Set(aliases.map(\.canonical)), "clause 1.1: expected the 19 canonical languages, got \(SyntaxLanguage.allCases.map(\.rawValue))")
    for language in SyntaxLanguage.allCases {
        let probe = probes[language.rawValue]!
        let got = await toks(probe, language.rawValue)
        #expect(!got.isEmpty, "clause 1.1: expected tokens for \(language.rawValue)")
    }
}

// clear-clause: syntax-colouring#1.1
@Test("syntax-colouring#1.1: names are trimmed of surrounding whitespace and compared in any case")
func namesAreTrimmedAndCaseInsensitive() async {
    for (canonical, names) in aliases {
        let probe = probes[canonical]!
        let want = await toks(probe, canonical)
        for name in [canonical] + names {
            for variant in [name.uppercased(), " \(name) ", "\t\(name.capitalized)\n", "  \(name.uppercased())"] {
                let got = await toks(probe, variant)
                #expect(got == want, "clause 1.1: expected \(variant.debugDescription) to colour like \(canonical), got [\(describe(got, in: probe))]")
            }
        }
    }
    let python = await toks("class A: pass", "python")
    let padded = await toks("class A: pass", " PY ")
    #expect(!python.isEmpty && padded == python, "clause 1.1: expected \" PY \" to give the tokens of python: [\(describe(python, in: "class A: pass"))], got [\(describe(padded, in: "class A: pass"))]")
}

// clear-clause: syntax-colouring#1.1
@Test("syntax-colouring#1.1: unknown or odd names give no tokens and never fail")
func unknownNamesGiveNothing() async {
    let code = "let x = \"s\" // c\n<a href=\"x\">{\"k\": 1}"
    for name in ["brainfuck", "", " ", "constructor", "__proto__", "prototype", "toString", "hasOwnProperty", "valueOf",
                 "swift!", "swi ft", "sw\u{0}ift", "😀", "swift\nx", "c#c", String(repeating: "a", count: 10_000), "Ｓwift", "pyth0n", "typescripts", "jsonl"] {
        let got = await toks(code, name)
        #expect(got.isEmpty, "clause 1.1: expected no tokens for the name \(name.prefix(20).debugDescription), got [\(describe(got, in: code))]")
    }
}

// clear-clause: syntax-colouring#1.1
@Test("syntax-colouring#1.1: fuzz: 300 random names never crash; names that aren't known give no tokens")
func randomNamesDoNotCrash() async {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    let known = Set(aliases.flatMap { [$0.canonical] + $0.aliases } + ["typescript", "ts", "tsx"])
    let code = "let x = 1 // c\n\"s\" {}"
    for _ in 0..<300 {
        let name = randomText(&rng, maxLength: 8, alphabet: ["a", "b", "s", "c", "+", "#", " ", "\n", "é", "😀", "-", "_", "0"])
        let got = await toks(code, name)
        if !known.contains(name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()) {
            #expect(got.isEmpty, "clause 1.1: expected no tokens for the name \(name.debugDescription), got \(got.count) (CLEAR_SEED=\(seed))")
        }
    }
}

// MARK: - 1.2 TypeScript

// clear-clause: syntax-colouring#1.2
@Test("syntax-colouring#1.2: `interface Foo { x: string }` as ts → interface keyword, Foo and string types; as javascript → only Foo")
func typeScriptExample() async {
    let code = "interface Foo { x: string }"
    for name in ["ts", "typescript", "tsx", "TS"] {
        let got = await toks(code, name)
        #expect(got == [SyntaxToken(range: NSRange(location: 0, length: 9), kind: .keyword),
                        SyntaxToken(range: NSRange(location: 10, length: 3), kind: .type),
                        SyntaxToken(range: NSRange(location: 19, length: 6), kind: .type)],
                "clause 1.2: expected interface {0, 9} keyword, Foo {10, 3} type, string {19, 6} type for \(name), got [\(describe(got, in: code))]")
    }
    for name in ["javascript", "js", "jsx", "mjs", "cjs", "node"] {
        let got = await toks(code, name)
        #expect(got == [SyntaxToken(range: NSRange(location: 10, length: 3), kind: .type)],
                "clause 1.2: expected only Foo {10, 3} type for \(name), got [\(describe(got, in: code))]")
    }
}

// clear-clause: syntax-colouring#1.2
@Test("syntax-colouring#1.2: each TypeScript extra keyword is a keyword in ts and not in javascript")
func typeScriptKeywords() async {
    let words = "interface type enum implements private public protected readonly declare namespace abstract keyof infer is satisfies".split(separator: " ").map(String.init)
    for w in words {
        let ts = await toks("\(w) x", "ts")
        #expect(ts.first == SyntaxToken(range: NSRange(location: 0, length: w.utf16.count), kind: .keyword), "clause 1.2: expected \(w) to be a keyword in ts, got [\(describe(ts, in: "\(w) x"))]")
        let js = await toks("\(w) x", "javascript")
        #expect(kind(at: 0, in: js) != .keyword, "clause 1.2: expected \(w) not to be a keyword in javascript, got [\(describe(js, in: "\(w) x"))]")
    }
}

// clear-clause: syntax-colouring#1.2
@Test("syntax-colouring#1.2: each TypeScript extra type name is a type in ts and not in javascript")
func typeScriptTypes() async {
    // `void` is left out: JavaScript has it as a keyword, which rule 1.5.1 would win. See the report.
    let words = "string number boolean any unknown never object symbol bigint".split(separator: " ").map(String.init)
    for w in words {
        let ts = await toks("x: \(w)", "ts")
        #expect(kind(at: 3, in: ts) == .type, "clause 1.2: expected \(w) to be a type in ts, got [\(describe(ts, in: "x: \(w)"))]")
        let js = await toks("x: \(w)", "javascript")
        #expect(kind(at: 3, in: js) == nil, "clause 1.2: expected \(w) not to be coloured in javascript, got [\(describe(js, in: "x: \(w)"))]")
    }
}

// clear-clause: syntax-colouring#1.2
@Test("syntax-colouring#1.2: ts uses JavaScript's rules: the same tokens as javascript where no extra applies")
func typeScriptKeepsJavaScriptRules() async {
    let code = "const s = `t` + \"u\" + 'v'; // c\n/* b */ function f(a) { return 0x1F }"
    let ts = await toks(code, "ts")
    let js = await toks(code, "javascript")
    #expect(!js.isEmpty && ts == js, "clause 1.2: expected ts to colour plain JavaScript like javascript, got [\(describe(ts, in: code))] vs [\(describe(js, in: code))]")
}
