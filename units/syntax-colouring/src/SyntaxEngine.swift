// clear-implements: syntax-colouring#1.1
// clear-implements: syntax-colouring#1.3
// clear-implements: syntax-colouring#1.9
import Foundation
import JavaScriptCore
import SyntaxColouringContract

/// The tokenizer script, `syntax.js`, shared by the source pane and the rendered page. It's read on the main actor
/// and handed to each engine: in Xcode 26, the package's `Bundle.module` is main-actor isolated.
enum SyntaxScript {
    static let source: String = {
        guard let url = Bundle.module.url(forResource: "syntax", withExtension: "js"),
              let source = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        return source
    }()
}

/// Runs the `syntax.js` tokenizer in Apple's built-in JavaScriptCore. Not thread-safe: each owner
/// (the main-actor engine, the background one for large texts) keeps its own.
nonisolated final class SyntaxEngine {
    private let context: JSContext?
    private let tokenizeFunction: JSValue?
    /// The token kinds, in `Syntax.TYPES` order.
    private let kinds: [SyntaxTokenKind?]

    init(script: String) {
        guard !script.isEmpty, let context = JSContext() else {
            context = nil
            tokenizeFunction = nil
            kinds = []
            return
        }
        context.evaluateScript(script)
        // Flattens the tokens into [start, end, typeIndex, …] in a typed array, which is cheap to read from Swift.
        context.evaluateScript("""
            function tokenizeFlat(code, language) {
              const definition = Syntax.language(language);
              if (!definition) return new Int32Array(0);
              const tokens = Syntax.tokenize(code, definition);
              const flat = new Int32Array(tokens.length * 3);
              tokens.forEach((token, index) => {
                flat[index * 3] = token.start;
                flat[index * 3 + 1] = token.end;
                flat[index * 3 + 2] = Syntax.TYPES.indexOf(token.type);
              });
              return flat;
            }
            """)
        self.context = context
        tokenizeFunction = context.objectForKeyedSubscript("tokenizeFlat")
        kinds = (context.evaluateScript("Syntax.TYPES")?.toArray() ?? [])
            .map { ($0 as? String).flatMap(SyntaxTokenKind.init(rawValue:)) }
    }

    /// The tokens (UTF-16 offsets, as `NSString` uses) for `code`.
    func tokens(in code: String, language: String) -> [SyntaxToken] {
        guard let context, let tokenizeFunction,
              let result = tokenizeFunction.call(withArguments: [code, language]) else { return [] }
        let ref = context.jsGlobalContextRef
        guard let object = JSValueToObject(ref, result.jsValueRef, nil),
              let bytes = JSObjectGetTypedArrayBytesPtr(ref, object, nil) else { return [] }
        let count = JSObjectGetTypedArrayLength(ref, object, nil)
        let values = bytes.bindMemory(to: Int32.self, capacity: count)
        var tokens: [SyntaxToken] = []
        tokens.reserveCapacity(count / 3)
        for index in stride(from: 0, to: count - 2, by: 3) {
            let start = Int(values[index]), end = Int(values[index + 1]), type = Int(values[index + 2])
            guard type >= 0, type < kinds.count, let kind = kinds[type] else { continue }
            tokens.append(SyntaxToken(range: NSRange(location: start, length: end - start), kind: kind))
        }
        return tokens
    }
}

/// Tokenizes large texts away from the main thread, so typing doesn't pause while they're coloured.
actor BackgroundSyntaxTokenizer {
    private let engine: SyntaxEngine

    init(script: String) {
        engine = SyntaxEngine(script: script)
    }

    func tokens(in code: String, language: String) -> [SyntaxToken] {
        guard !Task.isCancelled else { return [] }
        return engine.tokens(in: code, language: language)
    }
}

/// Tokenizes texts up to `SyntaxColouringLimits.backgroundTokenizingLength` on the main actor.
@MainActor
final class MainActorSyntaxTokenizer {
    private let engine: SyntaxEngine

    init(script: String) {
        engine = SyntaxEngine(script: script)
    }

    func tokens(in code: String, language: String) -> [SyntaxToken] {
        engine.tokens(in: code, language: language)
    }
}

/// The tokenizer handed to the source pane: short texts on the main actor, long ones in the background.
nonisolated final class JavaScriptSyntaxTokenizer: SyntaxTokenizing {
    private let mainActorTokenizer: MainActorSyntaxTokenizer
    private let backgroundTokenizer: BackgroundSyntaxTokenizer

    init(mainActorTokenizer: MainActorSyntaxTokenizer, backgroundTokenizer: BackgroundSyntaxTokenizer) {
        self.mainActorTokenizer = mainActorTokenizer
        self.backgroundTokenizer = backgroundTokenizer
    }

    func tokens(in code: String, language: String) async -> [SyntaxToken] {
        if (code as NSString).length > SyntaxColouringLimits.backgroundTokenizingLength {
            return await backgroundTokenizer.tokens(in: code, language: language)
        }
        return await mainActorTokenizer.tokens(in: code, language: language)
    }
}
