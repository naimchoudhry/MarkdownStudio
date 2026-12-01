import Foundation
import Testing
import SyntaxColouring
import SyntaxColouringContract

/// Builder checks of the tokenizer against the spec's examples (not evidence).
@MainActor
struct TokenizerTests {
    let tokenizer = SyntaxColouringUnit.makeTokenizer()

    func tokens(_ code: String, _ language: String) async -> [String] {
        let ns = code as NSString
        return await tokenizer.tokens(in: code, language: language).map {
            "\($0.kind.rawValue):\(ns.substring(with: $0.range))@\($0.range.location)"
        }
    }

    @Test func aliasesAndUnknownNames() async {
        #expect(await tokens("class A: pass", " PY ") == tokens("class A: pass", "python"))
        for name in ["brainfuck", "", "constructor", "__proto__", "toString"] {
            #expect(await tokens("let x = 1", name).isEmpty)
        }
    }

    @Test func typeScriptExtras() async {
        #expect(await tokens("interface Foo { x: string }", "ts")
                == ["keyword:interface@0", "type:Foo@10", "type:string@19"])
        #expect(await tokens("interface Foo { x: string }", "javascript") == ["type:Foo@10"])
    }

    @Test func examples() async {
        #expect(await tokens("let x = \"é😀\"", "swift") == ["keyword:let@0", "string:\"é😀\"@8"])
        #expect(await tokens("func load() { return URL(string: s) }", "swift")
                == ["keyword:func@0", "function:load@5", "keyword:return@14", "function:URL@21"])
        #expect(await tokens("Let MAX_VALUE URL", "swift") == ["type:Let@0"])
        #expect(await tokens("type id int\nfunc String() string", "go")
                == ["keyword:type@0", "type:id@5", "type:int@8", "keyword:func@12", "function:String@17", "type:string@26"])
        #expect(await tokens("$ echo hi # note", "sh") == ["function:echo@2", "comment:# note@10"])
        #expect(await tokens("#add { color: #fff }", "css") == ["number:#add@0", "property:color@7", "number:#fff@14"])
        #expect(await tokens("println!(\"hi\")", "rust") == ["function:println!@0", "string:\"hi\"@9"])
    }

    @Test func scriptTypesMatchKinds() {
        #expect(SyntaxColouringUnit.tokenizerScriptSource.contains("const TYPES = ['comment', 'string', 'number', 'keyword'"))
    }

    @Test func longTextsTokenizeInBackground() async {
        let code = String(repeating: "let a = 1\n", count: 20_001)
        let result = await tokenizer.tokens(in: code, language: "swift")
        #expect(result.count == 20_001 * 2)
    }
}
