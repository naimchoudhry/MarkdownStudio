import Foundation
import Testing
import SyntaxColouring
import SyntaxColouringContract

private let allLanguages = SyntaxLanguage.allCases.map(\.rawValue) + ["ts", "tsx", "jsx", "scss", "bash", "yml", "c++", "objective-c"]

private let fragments = ["let ", "func ", "class ", "def ", "\"", "'", "`", "//", "/*", "*/", "\n", "\r\n", "(", ")", "{", "}", "[", "]", "#", "@", "$", "<", ">",
                         "<!--", "-->", "0x1F", "1e5", "é", "😀", " ", ":", "-", "+", "!", "&amp;", "\\", "\"\"\"", "r#\"", "::", "%", "x", "Foo", "FOO", "true", "SELECT ",
                         "---", "@@ ", "#include", "<?", "|", ";", "&&", "=", "\t", "\u{0}", "\u{2028}", "e\u{301}", "\u{FEFF}"]

// MARK: - 1.3 Order, bounds, kinds

// clear-clause: syntax-colouring#1.3
@Test("syntax-colouring#1.3: Swift `let x = \"é😀\"` → `let` keyword {0, 3}, the string {8, 5}")
func orderExample() async {
    let code = "let x = \"é😀\""
    let got = await toks(code, "swift")
    #expect(got == [SyntaxToken(range: NSRange(location: 0, length: 3), kind: .keyword), SyntaxToken(range: NSRange(location: 8, length: 5), kind: .string)],
            "clause 1.3: expected keyword {0, 3} and string {8, 5}, got [\(describe(got, in: code))]")
}

// clear-clause: syntax-colouring#1.3
@Test("syntax-colouring#1.3: the empty text gives no tokens in any language")
func emptyTextNoTokens() async {
    for language in allLanguages {
        let got = await toks("", language)
        #expect(got.isEmpty, "clause 1.3: expected no tokens for empty text as \(language), got \(got)")
    }
}

// clear-clause: syntax-colouring#1.3
@Test("syntax-colouring#1.3: fuzz: 40 random texts in each language give ordered, non-overlapping, non-empty tokens inside the text")
func tokensAreWellFormedOnRandomText() async {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    for language in allLanguages {
        for _ in 0..<40 {
            let n = Int.random(in: 0...40, using: &rng)
            let code = (0..<n).map { _ in fragments.randomElement(using: &rng)! }.joined()
            let got = await toks(code, language)
            if let problem = tokensAreWellFormed(got, in: code) {
                Issue.record("clause 1.3: \(problem) in \(language) for \(code.debugDescription) (CLEAR_SEED=\(seed))")
            }
        }
    }
}

// clear-clause: syntax-colouring#1.3
@Test("syntax-colouring#1.3: the same text and language always give the same tokens")
func tokenizingIsDeterministic() async {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    for language in allLanguages {
        let code = (0..<30).map { _ in fragments.randomElement(using: &rng)! }.joined()
        let a = await toks(code, language), b = await toks(code, language)
        #expect(a == b, "clause 1.3: expected the same tokens twice for \(language) (CLEAR_SEED=\(seed))")
    }
}

// MARK: - 1.4 Scanning

// clear-clause: syntax-colouring#1.4
@Test("syntax-colouring#1.4: Swift `// let x = 1` is one comment token {0, 12}")
func commentSwallowsEverything() async {
    await expectExactly("1.4", "// let x = 1", "swift", [("// let x = 1", .comment)])
}

// clear-clause: syntax-colouring#1.4
@Test("syntax-colouring#1.4: an unterminated string ends at the end of its line: `\"abc`, LF, `let` → string {0, 4}, keyword {5, 3}")
func unterminatedStringEndsAtLineEnd() async {
    await expectExactly("1.4", "\"abc\nlet", "swift", [("\"abc", .string), ("let", .keyword)])
}

// clear-clause: syntax-colouring#1.4
@Test("syntax-colouring#1.4: an unterminated block comment runs to the end of the text (C)")
func unterminatedBlockComment() async {
    let code = "/* open\nint x;"
    let got = await toks(code, "c")
    #expect(got == [SyntaxToken(range: NSRange(location: 0, length: code.utf16.count), kind: .comment)], "clause 1.4: expected one comment over all of it, got [\(describe(got, in: code))]")
}

// clear-clause: syntax-colouring#1.4
@Test("syntax-colouring#1.4: property: a Swift comment `// ` + any text without a line feed is one token, whatever it contains")
func lineCommentIsOneToken() async {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    for _ in 0..<150 {
        let n = Int.random(in: 0...20, using: &rng)
        let body = (0..<n).map { _ in fragments.filter { !$0.unicodeScalars.contains { $0 == "\n" || $0 == "\r" } }.randomElement(using: &rng)! }.joined()
        let code = "// " + body
        let got = await toks(code, "swift")
        #expect(got == [SyntaxToken(range: NSRange(location: 0, length: code.utf16.count), kind: .comment)], "clause 1.4: expected one comment token for \(code.debugDescription), got [\(describe(got, in: code))] (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: syntax-colouring#1.4
@Test("syntax-colouring#1.4: property: a Swift string \"…\" with no quote, backslash or line feed inside is one token, and nothing in it is found")
func stringIsOneToken() async {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    let pieces = ["let ", "func ", "// ", "/*", "123", "true", "@x", "#if", " ", "é", "😀", "Foo", "(", ")"]
    for _ in 0..<150 {
        let n = Int.random(in: 0...12, using: &rng)
        let body = (0..<n).map { _ in pieces.randomElement(using: &rng)! }.joined()
        let code = "\"" + body + "\""
        let got = await toks(code, "swift")
        #expect(got == [SyntaxToken(range: NSRange(location: 0, length: code.utf16.count), kind: .string)], "clause 1.4: expected one string token for \(code.debugDescription), got [\(describe(got, in: code))] (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: syntax-colouring#1.4
@Test("syntax-colouring#1.4: property: an unterminated C block comment is one token to the end whatever follows /*")
func blockCommentToEnd() async {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    let pieces = ["int ", "\"", "'", "//", "\n", "x", "é", "😀", "(", " ", "#include"]
    for _ in 0..<100 {
        let n = Int.random(in: 0...15, using: &rng)
        let code = "/*" + (0..<n).map { _ in pieces.randomElement(using: &rng)! }.joined()
        let got = await toks(code, "c")
        #expect(got == [SyntaxToken(range: NSRange(location: 0, length: code.utf16.count), kind: .comment)], "clause 1.4: expected one comment token for \(code.debugDescription), got [\(describe(got, in: code))] (CLEAR_SEED=\(seed))")
    }
}

// MARK: - 1.5 Words

// clear-clause: syntax-colouring#1.5
@Test("syntax-colouring#1.5: Swift `func load() { return URL(string: s) }`")
func wordExampleSwift() async {
    await expectExactly("1.5", "func load() { return URL(string: s) }", "swift",
                        [("func", .keyword), ("load", .function), ("return", .keyword), ("URL", .function)])
}

// clear-clause: syntax-colouring#1.5
@Test("syntax-colouring#1.5: Swift `Let MAX_VALUE URL` → only `Let` as a type")
func wordExampleCapitals() async {
    await expectExactly("1.5", "Let MAX_VALUE URL", "swift", [("Let", .type)])
}

// clear-clause: syntax-colouring#1.5
@Test("syntax-colouring#1.5: SQL `SELECT name FROM users WHERE \"id\" = 1`")
func wordExampleSQL() async {
    await expectExactly("1.5", "SELECT name FROM users WHERE \"id\" = 1", "sql",
                        [("SELECT", .keyword), ("FROM", .keyword), ("WHERE", .keyword), ("\"id\"", .property), ("1", .number)])
}

// clear-clause: syntax-colouring#1.5
@Test("syntax-colouring#1.5: JavaScript `foo (1)` and `bar`, LF, `(2)` → foo and bar are functions")
func wordExampleCallAfterSpace() async {
    await expectExactly("1.5", "foo (1)", "javascript", [("foo", .function), ("1", .number)])
    await expectExactly("1.5", "bar\n(2)", "javascript", [("bar", .function), ("2", .number)])
}

// clear-clause: syntax-colouring#1.5
@Test("syntax-colouring#1.5: a word is a keyword, else a literal, else a declared name, else a built-in type, else a capitalised type, else a call")
func wordRulesInOrder() async {
    let swiftKeyword = await toks("if", "swift")
    #expect(kind(at: 0, in: swiftKeyword) == .keyword, "clause 1.5: expected `if` as a keyword (rule 1)")
    for lit in ["true", "false", "nil", "self"] {
        let t = await toks(lit, "swift")
        #expect(kind(at: 0, in: t) == .literal, "clause 1.5: expected `\(lit)` as a literal (rule 2), got [\(describe(t, in: lit))]")
    }
    let declared = await toks("class foo", "swift")
    #expect(kind(at: 6, in: declared) == .type, "clause 1.5: expected `foo` after `class` as a type (rule 3)")
    let fn = await toks("func foo", "swift")
    #expect(kind(at: 5, in: fn) == .function, "clause 1.5: expected `foo` after `func` as a function (rule 3)")
    let tabs = await toks("class\t\tfoo", "swift")
    #expect(kind(at: 7, in: tabs) == .type, "clause 1.5: expected `foo` after tabs as a type")
    let builtin = await toks("int", "c")
    #expect(kind(at: 0, in: builtin) == .type, "clause 1.5: expected `int` as a built-in type (rule 4)")
    let cap = await toks("Foo_bar", "swift")
    #expect(cap == [SyntaxToken(range: NSRange(location: 0, length: 7), kind: .type)], "clause 1.5: expected `Foo_bar` as a type (rule 5), got [\(describe(cap, in: "Foo_bar"))]")
    let call = await toks("foo(1)", "swift")
    #expect(kind(at: 0, in: call) == .function, "clause 1.5: expected `foo(` as a call (rule 6)")
    let capCall = await toks("Foo(1)", "swift")
    #expect(kind(at: 0, in: capCall) == .type, "clause 1.5: expected `Foo(` as a type, since rule 5 comes before rule 6")
    let plain = await toks("foo bar", "swift")
    #expect(plain.isEmpty, "clause 1.5: expected no token for plain words, got [\(describe(plain, in: "foo bar"))]")
}

// clear-clause: syntax-colouring#1.5
@Test("syntax-colouring#1.5: a keyword isn't coloured as a declaration or a call; an all-capitals word isn't a type by rule 5")
func wordMustNots() async {
    let code = "func func(x)"
    let got = await toks(code, "swift")
    #expect(kind(at: 5, in: got) == .keyword, "clause 1.5: expected a keyword after `func` to stay a keyword, got [\(describe(got, in: code))]")
    let ret = await toks("return (1)", "swift")
    #expect(kind(at: 0, in: ret) == .keyword, "clause 1.5: expected `return (` to be a keyword, not a call")
    for w in ["URL", "A", "ABC", "MAX_VALUE", "X1"] {
        let t = await toks(w, "swift")
        #expect(t.isEmpty, "clause 1.5: expected all-capitals `\(w)` to get no kind, got [\(describe(t, in: w))]")
    }
}

// clear-clause: syntax-colouring#1.5
@Test("syntax-colouring#1.5: names compare exactly, except in SQL where keywords and types compare in any case")
func caseRules() async {
    for code in ["Func", "IF", "True", "NIL", "Int"] {
        let t = await toks(code, "swift")
        let k = kind(at: 0, in: t)
        #expect(k == nil || k == .type, "clause 1.5: expected `\(code)` not to be a keyword or literal in Swift, got \(String(describing: k))")
    }
    for code in ["select", "Select", "SELECT", "sElEcT", "from", "WHERE"] {
        let t = await toks(code, "sql")
        #expect(kind(at: 0, in: t) == .keyword, "clause 1.5: expected `\(code)` as a keyword in SQL, got [\(describe(t, in: code))]")
    }
    for code in ["int", "INT", "Varchar", "VARCHAR", "uuid"] {
        let t = await toks(code, "sql")
        #expect(kind(at: 0, in: t) == .type, "clause 1.5: expected `\(code)` as a type in SQL, got [\(describe(t, in: code))]")
    }
}

// MARK: - 1.6 Declarations, built-in types, capitalised types

private let functionDeclarers: [(String, [String])] = [("swift", ["func"]), ("python", ["def"]), ("javascript", ["function"]), ("kotlin", ["fun"]),
                                                       ("go", ["func"]), ("rust", ["fn"]), ("ruby", ["def"])]
private let typeDeclarers: [(String, [String])] = [
    ("swift", ["class", "struct", "enum", "protocol", "extension", "actor", "typealias", "associatedtype"]),
    ("python", ["class"]), ("javascript", ["class"]), ("c", ["struct", "enum", "union", "typedef"]),
    ("cpp", ["class", "struct", "enum", "union", "namespace"]), ("java", ["class", "interface", "enum", "record"]),
    ("kotlin", ["class", "interface", "object", "typealias"]), ("csharp", ["class", "struct", "interface", "enum", "record"]),
    ("go", ["type"]), ("rust", ["struct", "enum", "trait", "type", "impl"]), ("ruby", ["class", "module"]),
]

// clear-clause: syntax-colouring#1.6
@Test("syntax-colouring#1.6: each function-declaring keyword makes the next word a function, even in lower case")
func functionDeclarations() async {
    for (language, words) in functionDeclarers {
        for w in words {
            let code = "\(w) name"
            let got = await toks(code, language)
            #expect(kind(at: w.utf16.count + 1, in: got) == .function, "clause 1.6: expected `name` after `\(w)` to be a function in \(language), got [\(describe(got, in: code))]")
        }
    }
}

// clear-clause: syntax-colouring#1.6
@Test("syntax-colouring#1.6: each type-declaring keyword makes the next word a type, even in lower case")
func typeDeclarations() async {
    for (language, words) in typeDeclarers {
        for w in words {
            let code = "\(w) name"
            let got = await toks(code, language)
            #expect(kind(at: w.utf16.count + 1, in: got) == .type, "clause 1.6: expected `name` after `\(w)` to be a type in \(language), got [\(describe(got, in: code))]")
        }
    }
}

// clear-clause: syntax-colouring#1.6
@Test("syntax-colouring#1.6: Python `class point:` → `point` is a type")
func pythonClassExample() async {
    let code = "class point:"
    let got = await toks(code, "python")
    #expect(kind(at: 6, in: got) == .type, "clause 1.6: expected `point` as a type, got [\(describe(got, in: code))]")
}

// clear-clause: syntax-colouring#1.6
@Test("syntax-colouring#1.6: Go `type id int` / `func String() string`")
func goExample() async {
    await expectExactly("1.6", "type id int\nfunc String() string", "go",
                        [("type", .keyword), ("id", .type), ("int", .type), ("func", .keyword), ("String", .function), ("string", .type)])
}

private let c = ["void", "char", "short", "int", "long", "float", "double", "signed", "unsigned", "bool", "size_t"]
private let builtinTypes: [(String, [String])] = [
    ("python", ["int", "float", "str", "bool", "list", "dict", "set", "tuple", "bytes", "object", "type", "complex", "frozenset"]),
    ("c", c), ("cpp", c + ["wchar_t", "char8_t", "char16_t", "char32_t", "string", "vector", "map"]), ("objc", c + ["BOOL", "SEL", "Class"]),
    ("java", ["boolean", "byte", "char", "short", "int", "long", "float", "double"]),
    ("csharp", ["bool", "byte", "char", "decimal", "double", "float", "int", "long", "object", "sbyte", "short", "string", "uint", "ulong", "ushort", "dynamic"]),
    ("go", ["bool", "byte", "complex64", "complex128", "error", "float32", "float64", "int", "int8", "int16", "int32", "int64", "rune", "string", "uint", "uint8", "uint16", "uint32", "uint64", "uintptr", "any"]),
    ("rust", ["i8", "i16", "i32", "i64", "i128", "isize", "u8", "u16", "u32", "u64", "u128", "usize", "f32", "f64", "bool", "char", "str", "String", "Vec", "Option", "Result", "Box"]),
    ("sql", ["int", "integer", "bigint", "smallint", "decimal", "numeric", "float", "real", "double", "varchar", "char", "text", "date", "time", "timestamp", "boolean", "blob", "json", "uuid", "serial"]),
]

// clear-clause: syntax-colouring#1.6
@Test("syntax-colouring#1.6: each language's built-in type names are types")
func builtinTypeNames() async {
    for (language, words) in builtinTypes {
        for w in words {
            let got = await toks(w, language)
            #expect(got == [SyntaxToken(range: NSRange(location: 0, length: w.utf16.count), kind: .type)], "clause 1.6: expected `\(w)` as a type in \(language), got [\(describe(got, in: w))]")
        }
    }
}

// clear-clause: syntax-colouring#1.6
@Test("syntax-colouring#1.6: a capitalised word is a type in swift, python, javascript, c, cpp, objc, java, kotlin, csharp, rust and ruby, but not in Go or SQL")
func capitalisedTypes() async {
    for language in ["swift", "python", "javascript", "c", "cpp", "objc", "java", "kotlin", "csharp", "rust", "ruby"] {
        let got = await toks("Foo", language)
        #expect(got == [SyntaxToken(range: NSRange(location: 0, length: 3), kind: .type)], "clause 1.6: expected `Foo` as a type in \(language), got [\(describe(got, in: "Foo"))]")
    }
    for language in ["go", "sql"] {
        let got = await toks("Foo Bar Users", language)
        #expect(got.isEmpty, "clause 1.6: expected no type for capitalised words in \(language), got [\(describe(got, in: "Foo Bar Users"))]")
    }
}

// clear-clause: syntax-colouring#1.6
@Test("syntax-colouring#1.6: json, shell, html, css, yaml and diff have no declaring keywords, built-in types or capitalised types")
func languagesWithoutTypes() async {
    for language in ["json", "yaml", "diff", "css"] {
        let code = "Foo class name int"
        let got = await toks(code, language)
        #expect(!got.contains { $0.kind == .type && language != "css" }, "clause 1.6: expected no type in \(language) for \(code.debugDescription), got [\(describe(got, in: code))]")
    }
    let shell = await toks("class name", "shell")
    #expect(kind(at: 6, in: shell) != .type, "clause 1.6: expected no declared type in shell")
}

// MARK: - 1.7 Shell commands

// clear-clause: syntax-colouring#1.7
@Test("syntax-colouring#1.7: `ls -la | grep foo` → ls and grep functions")
func shellPipeline() async {
    await expectExactly("1.7", "ls -la | grep foo", "shell", [("ls", .function), ("grep", .function)])
}

// clear-clause: syntax-colouring#1.7
@Test("syntax-colouring#1.7: `$ echo hi # note` → echo function, `# note` comment")
func shellPrompt() async {
    await expectExactly("1.7", "$ echo hi # note", "shell", [("echo", .function), ("# note", .comment)])
}

// clear-clause: syntax-colouring#1.7
@Test("syntax-colouring#1.7: a command starts after |, ;, &, (, a lone $ or %, or line start; arguments and options aren't commands")
func shellCommandPositions() async {
    for (code, commands) in [("a; b", ["a", "b"]), ("a && b", ["a", "b"]), ("(cd x)", ["cd"]), ("% ls", ["ls"]), ("  ls\nrm", ["ls", "rm"]),
                             ("git commit -m msg", ["git"]), ("a & b", ["a", "b"]), ("x | y | z", ["x", "y", "z"])] {
        let got = await toks(code, "shell")
        let functions = got.filter { $0.kind == .function }.map { (code as NSString).substring(with: $0.range) }
        #expect(functions == commands, "clause 1.7: expected commands \(commands) in \(code.debugDescription), got \(functions)")
    }
    let args = await toks("git commit -m msg --force", "shell")
    #expect(args.count == 1, "clause 1.7: expected only `git` coloured, got [\(describe(args, in: "git commit -m msg --force"))]")
}

// MARK: - 1.8 Other tokens

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: swift: comments, strings, @name, #name, numbers")
func swiftTokens() async {
    await expectExactly("1.8", "// hi", "swift", [("// hi", .comment)])
    await expectExactly("1.8", "/* a\nb */", "swift", [("/* a\nb */", .comment)])
    await expectExactly("1.8", "\"s\"", "swift", [("\"s\"", .string)])
    await expectExactly("1.8", "\"\"\"\nx \"y\"\n\"\"\"", "swift", [("\"\"\"\nx \"y\"\n\"\"\"", .string)])
    await expectExactly("1.8", "#\"\"\"\nx \"\"\n\"\"\"#", "swift", [("#\"\"\"\nx \"\"\n\"\"\"#", .string)])
    await expectExactly("1.8", "@main", "swift", [("@main", .attribute)])
    await expectExactly("1.8", "#if", "swift", [("#if", .preprocessor)])
    await expectIncludes("1.8", "#available(iOS 13, *)", "swift", [("#available", .preprocessor), ("13", .number)])
    for n in ["42", "0xFF_ff", "0b1010", "0o17", "1_000", "3.14", "1e10", "2.5e-3", "10u", "1.5f"] {
        await expectExactly("1.8", n, "swift", [(n, .number)])
    }
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: python: # comments, prefixed and triple-quoted strings, decorators, numbers")
func pythonTokens() async {
    await expectExactly("1.8", "# c", "python", [("# c", .comment)])
    for s in ["'a'", "\"b\"", "\"\"\"c\nd\"\"\"", "'''e'''", "r\"raw\"", "rb'x'", "f\"{x}\"", "u'z'", "Rb\"y\""] {
        await expectExactly("1.8", s, "python", [(s, .string)])
    }
    await expectExactly("1.8", "@property", "python", [("@property", .attribute)])
    await expectExactly("1.8", "@a.b.c", "python", [("@a.b.c", .attribute)])
    for n in ["7", "0x1f", "1_0", "2.5", "1e3"] { await expectExactly("1.8", n, "python", [(n, .number)]) }
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: javascript: comments, template, double and single strings, numbers")
func javascriptTokens() async {
    await expectExactly("1.8", "// c", "javascript", [("// c", .comment)])
    await expectExactly("1.8", "/* c */", "javascript", [("/* c */", .comment)])
    for s in ["`t`", "\"d\"", "'s'"] { await expectExactly("1.8", s, "javascript", [(s, .string)]) }
    for n in ["5", "0xAB", "0b11", "0o7", "1.5e3"] { await expectExactly("1.8", n, "javascript", [(n, .number)]) }
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: JSON `{\"a\": [1, -2.5e3, true, null], \"b\": \"x\"}`")
func jsonExample() async {
    await expectExactly("1.8", "{\"a\": [1, -2.5e3, true, null], \"b\": \"x\"}", "json",
                        [("\"a\"", .property), ("1", .number), ("-2.5e3", .number), ("true", .literal), ("null", .literal), ("\"b\"", .property), ("\"x\"", .string)])
    await expectExactly("1.8", "{\"a\"  :1, \"false\": false}", "json", [("\"a\"", .property), ("1", .number), ("\"false\"", .property), ("false", .literal)])
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: shell: # comments after whitespace only, strings, variables")
func shellTokens() async {
    await expectExactly("1.8", "# c", "shell", [("# c", .comment)])
    await expectIncludes("1.8", "echo # c", "shell", [("# c", .comment)])
    let notComment = await toks("echo a#b", "shell")
    #expect(!notComment.contains { $0.kind == .comment }, "clause 1.8: expected no comment for `a#b`, got [\(describe(notComment, in: "echo a#b"))]")
    await expectIncludes("1.8", "echo \"a\" 'b'", "shell", [("\"a\"", .string), ("'b'", .string)])
    for v in ["$name", "${x:-y}", "$@", "$*", "$#", "$?", "$$", "$!", "$0", "$9", "$-"] {
        await expectIncludes("1.8", "echo \(v)", "shell", [(v, .variable)])
    }
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: html: comments, doctype, tags, attributes, strings, entities")
func htmlTokens() async {
    await expectExactly("1.8", "<!-- c -->", "html", [("<!-- c -->", .comment)])
    await expectExactly("1.8", "<!DOCTYPE html>", "html", [("<!DOCTYPE html>", .keyword)])
    await expectExactly("1.8", "<div class=\"a\">", "html", [("<div", .keyword), ("class", .attribute), ("\"a\"", .string), (">", .keyword)])
    await expectExactly("1.8", "<br/>", "html", [("<br", .keyword), ("/>", .keyword)])
    await expectExactly("1.8", "</div>", "html", [("</div", .keyword), (">", .keyword)])
    await expectIncludes("1.8", "<p>a &amp; b</p>", "html", [("&amp;", .literal)])
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: css: comments, strings, @rules, !important, hex colours, units, properties, selectors, literals")
func cssTokens() async {
    await expectExactly("1.8", "/* c */", "css", [("/* c */", .comment)])
    await expectExactly("1.8", "// c", "css", [("// c", .comment)])
    await expectIncludes("1.8", "a { content: \"x\"; }", "css", [("content", .property), ("\"x\"", .string)])
    await expectIncludes("1.8", "@media screen { }", "css", [("@media", .keyword)])
    await expectIncludes("1.8", "a { color: red !important }", "css", [("color", .property), ("!important", .keyword)])
    await expectExactly("1.8", "#add { color: #fff }", "css", [("#add", .number), ("color", .property), ("#fff", .number)])
    for unit in ["px", "em", "rem", "%", "vh", "vw", "vmin", "vmax", "ch", "ex", "pt", "s", "ms", "deg", "fr"] {
        await expectIncludes("1.8", "a { width: 10\(unit) }", "css", [("10\(unit)", .number)])
    }
    await expectIncludes("1.8", ".box { x: 1 }", "css", [(".box", .type)])
    await expectIncludes("1.8", "#main { x: 1 }", "css", [("#main", .type)])
    for lit in ["inherit", "initial", "unset", "none", "auto", "transparent", "currentColor"] {
        await expectIncludes("1.8", "a { x: \(lit) }", "css", [(lit, .literal)])
    }
    let hover = await toks("a:hover {\n}", "css")
    #expect(!hover.contains { $0.kind == .property }, "clause 1.8: expected `a:hover` not to be a property, got [\(describe(hover, in: "a:hover {\n}"))]")
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: c, cpp, objc: comments, preprocessor directives, strings, character literals, numbers, objc @-strings and keywords")
func cFamilyTokens() async {
    for language in ["c", "cpp", "objc"] {
        await expectExactly("1.8", "// c", language, [("// c", .comment)])
        await expectExactly("1.8", "/* c */", language, [("/* c */", .comment)])
        await expectIncludes("1.8", "#include <x.h>", language, [("#include", .preprocessor)])
        await expectIncludes("1.8", "#  define X 1", language, [("#  define", .preprocessor)])
        await expectIncludes("1.8", "x = \"s\"; y = 'c';", language, [("\"s\"", .string), ("'c'", .string)])
        for n in ["12", "0x1F", "1.5e3", "10UL"] { await expectIncludes("1.8", "x = \(n);", language, [(n, .number)]) }
    }
    await expectIncludes("1.8", "x = @\"s\";", "objc", [("@\"s\"", .string)])
    await expectIncludes("1.8", "@interface A", "objc", [("@interface", .keyword)])
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: java and kotlin: comments, triple-quoted and ordinary strings, annotations, numbers")
func javaKotlinTokens() async {
    for language in ["java", "kotlin"] {
        await expectExactly("1.8", "// c", language, [("// c", .comment)])
        await expectExactly("1.8", "/* c */", language, [("/* c */", .comment)])
        for s in ["\"\"\"a\nb\"\"\"", "\"s\"", "'c'"] { await expectExactly("1.8", s, language, [(s, .string)]) }
        await expectExactly("1.8", "@Override", language, [("@Override", .attribute)])
        await expectExactly("1.8", "0x1F", language, [("0x1F", .number)])
    }
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: csharp: comments, directives, three string forms, attributes, numbers")
func csharpTokens() async {
    await expectExactly("1.8", "// c", "csharp", [("// c", .comment)])
    await expectIncludes("1.8", "#region Foo", "csharp", [("#region", .preprocessor)])
    for s in ["\"s\"", "@\"s\"", "$\"s\""] { await expectExactly("1.8", s, "csharp", [(s, .string)]) }
    for code in ["[Serializable]", "[Obsolete(\"x\")]"] {
        let got = await toks(code, "csharp")
        #expect(kind(at: 1, in: got) == .attribute, "clause 1.8: expected the attribute name in \(code) to be an attribute, got [\(describe(got, in: code))]")
    }
    await expectExactly("1.8", "0xFF", "csharp", [("0xFF", .number)])
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: go: comments, raw strings, strings, characters, numbers")
func goTokens() async {
    await expectExactly("1.8", "// c", "go", [("// c", .comment)])
    await expectExactly("1.8", "/* c */", "go", [("/* c */", .comment)])
    for s in ["`raw\nx`", "\"s\"", "'c'"] { await expectExactly("1.8", s, "go", [(s, .string)]) }
    await expectExactly("1.8", "0x1F", "go", [("0x1F", .number)])
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: rust: comments, raw and byte strings, lifetimes, attributes, macros, numbers; `println!(\"hi\")`")
func rustTokens() async {
    await expectExactly("1.8", "println!(\"hi\")", "rust", [("println!", .function), ("\"hi\"", .string)])
    await expectExactly("1.8", "// c", "rust", [("// c", .comment)])
    for s in ["r#\"raw\"#", "b\"by\"", "\"s\"", "'c'"] { await expectExactly("1.8", s, "rust", [(s, .string)]) }
    await expectIncludes("1.8", "&'a str", "rust", [("'a", .attribute)])
    await expectExactly("1.8", "#[derive(Debug)]", "rust", [("#[derive(Debug)]", .attribute)])
    await expectExactly("1.8", "#![allow(x)]", "rust", [("#![allow(x)]", .attribute)])
    await expectExactly("1.8", "0xFF_u8", "rust", [("0xFF_u8", .number)])
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: Rust `0xFF_u8 1u32 2.5f64` → number {0, 7}, number {8, 4}, number {13, 6}, suffix included")
func rustNumberSuffixExample() async {
    let code = "0xFF_u8 1u32 2.5f64"
    let got = await toks(code, "rust")
    let want = [SyntaxToken(range: NSRange(location: 0, length: 7), kind: .number), SyntaxToken(range: NSRange(location: 8, length: 4), kind: .number),
                SyntaxToken(range: NSRange(location: 13, length: 6), kind: .number)]
    #expect(got == want, "clause 1.8: expected number {0, 7}, {8, 4}, {13, 6}, got [\(describe(got, in: code))]")
}

/// The languages whose 1.8 entry lists plain "numbers": they share one number rule.
private let plainNumberLanguages = ["swift", "python", "javascript", "c", "cpp", "objc", "java", "kotlin", "csharp", "go", "rust", "ruby", "sql", "yaml"]

private func numberContext(_ number: String, _ language: String) -> String { language == "yaml" ? "v: \(number)" : "v = \(number)" }

/// A problem if `number` inside `code` is not covered by exactly one number token with exactly its range.
private func numberProblem(_ number: String, in code: String, _ tokens: [SyntaxToken]) -> String? {
    let start = (code as NSString).range(of: number, options: .backwards).location
    let want = NSRange(location: start, length: (number as NSString).length)
    let overlapping = tokens.filter { NSIntersectionRange($0.range, want).length > 0 }
    if overlapping.count == 1, overlapping[0].range == want, overlapping[0].kind == .number { return nil }
    return "expected one number token \(want), got [\(describe(overlapping, in: code))]"
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: a number's suffix (a letter, then letters and digits) is part of the one number token in every language with plain numbers")
func numberSuffixInEveryLanguage() async {
    for language in plainNumberLanguages {
        for number in ["0xFF_u8", "1u32", "2.5f64", "7i128", "0b101_u8", "0o17usize", "1_000u64", "1e3f32"] {
            let code = numberContext(number, language)
            let got = await toks(code, language)
            if let problem = numberProblem(number, in: code, got) { Issue.record("clause 1.8: \(language) `\(code)`: \(problem)") }
        }
    }
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: a suffix without digits stays one number, and the digits of a suffix never end the number early")
func numberSuffixMustNotSplit() async {
    for language in plainNumberLanguages {
        for number in ["1u", "10UL", "3f", "1u8", "1u8x9"] {
            let code = numberContext(number, language)
            let got = await toks(code, language)
            if let problem = numberProblem(number, in: code, got) { Issue.record("clause 1.8: \(language) `\(code)`: \(problem)") }
        }
    }
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: property: 120 generated numbers with a suffix are one number token each (Rust and the shared rule)")
func numberSuffixProperty() async {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    let bodies = ["7", "42", "0xFF", "0xdead_beef", "0b1010", "0o17", "1_000", "2.5", "3.14", "1e3", "2.5e3"]
    let firstLetters = Array("gijklmnpqrsuvwyzGIJKLMNPQRSUVWYZ")   // not a digit of any base, not e, x, b, o
    let rest = Array("abcdefghijklmnopqrstuvwxyz0123456789ABCDEFXYZ")
    for i in 0..<120 {
        let suffix = String(firstLetters.randomElement(using: &rng)!) + String((0..<Int.random(in: 0...4, using: &rng)).map { _ in rest.randomElement(using: &rng)! })
        let body = bodies.randomElement(using: &rng)!
        let separator = ["1e3", "2.5e3"].contains(body) ? "" : (Bool.random(using: &rng) ? "_" : "")   // no `_` after an exponent: the clause is silent there
        let number = body + separator + suffix
        let language = i % 2 == 0 ? "rust" : plainNumberLanguages.randomElement(using: &rng)!
        let code = numberContext(number, language)
        let got = await toks(code, language)
        if let problem = numberProblem(number, in: code, got) { Issue.record("clause 1.8: \(language) `\(code)`: \(problem) (CLEAR_SEED=\(seed), case \(i))") }
    }
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: ruby: comments, strings, symbols, variables, numbers")
func rubyTokens() async {
    await expectExactly("1.8", "# c", "ruby", [("# c", .comment)])
    for s in ["\"s\"", "'s'"] { await expectExactly("1.8", s, "ruby", [(s, .string)]) }
    await expectIncludes("1.8", "x = :sym", "ruby", [(":sym", .literal)])
    await expectExactly("1.8", "@v", "ruby", [("@v", .variable)])
    await expectExactly("1.8", "@@v", "ruby", [("@@v", .variable)])
    await expectExactly("1.8", "$v", "ruby", [("$v", .variable)])
    await expectExactly("1.8", "0x1F", "ruby", [("0x1F", .number)])
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: sql: comments, strings, quoted identifiers, numbers")
func sqlTokens() async {
    await expectExactly("1.8", "-- c", "sql", [("-- c", .comment)])
    await expectExactly("1.8", "/* c */", "sql", [("/* c */", .comment)])
    await expectExactly("1.8", "'s'", "sql", [("'s'", .string)])
    await expectExactly("1.8", "\"id\"", "sql", [("\"id\"", .property)])
    await expectExactly("1.8", "12.5", "sql", [("12.5", .number)])
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: yaml: comments, keys, strings, `---`, numbers")
func yamlTokens() async {
    await expectExactly("1.8", "# c", "yaml", [("# c", .comment)])
    await expectExactly("1.8", "key: value", "yaml", [("key", .property)])
    await expectExactly("1.8", "key:", "yaml", [("key", .property)])
    await expectIncludes("1.8", "a: \"s\"", "yaml", [("a", .property), ("\"s\"", .string)])
    await expectExactly("1.8", "---", "yaml", [("---", .keyword)])
    await expectIncludes("1.8", "a: 12", "yaml", [("12", .number)])
    await expectIncludes("1.8", "a: b # c", "yaml", [("# c", .comment)])
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: diff: `--- a`, `+++ b`, `@@ -1 +1 @@`, `-old`, `+new` → deleted, inserted, attribute, deleted, inserted")
func diffExample() async {
    let code = "--- a\n+++ b\n@@ -1 +1 @@\n-old\n+new"
    let got = await toks(code, "diff")
    let starts = [0, 6, 12, 24, 29]
    #expect(got.map(\.kind) == [.deleted, .inserted, .attribute, .deleted, .inserted], "clause 1.8: expected deleted, inserted, attribute, deleted, inserted, got [\(describe(got, in: code))]")
    #expect(got.map(\.range.location) == starts, "clause 1.8: expected the tokens to start each line at \(starts), got \(got.map(\.range.location))")
    let lineEnds = [5, 11, 23, 28, 33]
    for (t, end) in zip(got, lineEnds) { #expect(t.range.location + t.range.length >= end - 1 && t.range.location + t.range.length <= end + 1, "clause 1.8: expected the token to cover its line up to \(end), got \(t.range)") }
    await expectIncludes("1.8", "diff --git a b\nindex 1..2", "diff", [("diff --git a b", .comment), ("index 1..2", .comment)])
}

// clear-clause: syntax-colouring#1.8
@Test("syntax-colouring#1.8: text no pattern covers (punctuation and spaces) isn't coloured")
func uncoveredTextStaysUncoloured() async {
    for language in ["swift", "python", "javascript", "c", "cpp", "java", "kotlin", "csharp", "go", "rust", "ruby", "sql"] {
        let code = "{ } [ ] ; , + * = ^ ~ | & .\n  \t"
        let got = await toks(code, language)
        #expect(got.isEmpty, "clause 1.8: expected no tokens for punctuation in \(language), got [\(describe(got, in: code))]")
    }
}
