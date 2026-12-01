// clear-contract: syntax-colouring
import Foundation

/// The kinds of token the colouring distinguishes, in the order the tokenizer script lists them.
nonisolated public enum SyntaxTokenKind: String, CaseIterable, Sendable {
    case comment, string, number, keyword, literal, type, function, attribute, preprocessor, property, variable,
         inserted, deleted
}

/// A coloured span of source code. `range` is in UTF-16 offsets, as `NSString` uses.
nonisolated public struct SyntaxToken: Equatable, Sendable {
    public let range: NSRange
    public let kind: SyntaxTokenKind

    public init(range: NSRange, kind: SyntaxTokenKind) {
        self.range = range
        self.kind = kind
    }
}

/// Splits source code into coloured tokens.
nonisolated public protocol SyntaxTokenizing: Sendable {
    /// The tokens for `code` in `language` (a name or alias such as "swift", "py", "c++"), in order and not
    /// overlapping. Unknown languages give no tokens.
    func tokens(in code: String, language: String) async -> [SyntaxToken]
}

/// An sRGB colour as 0xRRGGBB.
nonisolated public struct SyntaxColour: Equatable, Sendable {
    public let light: UInt32
    public let dark: UInt32

    public init(light: UInt32, dark: UInt32) {
        self.light = light
        self.dark = dark
    }
}

// MARK: - Entry point (added by the drafter, group C)

/// What the builder's `public enum SyntaxColouringUnit: SyntaxColouringEntryPoint` provides. The evidence and
/// `app/` call these; the source pane and the rendered page receive the tokenizer and the script from `app/`.
public protocol SyntaxColouringEntryPoint {
    /// The text of the tokenizer script (`syntax.js`). Evaluating it defines the global `Syntax` described by
    /// `SyntaxScriptAPI`. The rendered page loads this same script, so both panes tokenize identically.
    static var tokenizerScriptSource: String { get }
    /// A tokenizer that runs `tokenizerScriptSource`. `tokens(in:language:)` may be called from any task;
    /// for long texts it must not block the main actor while it works.
    static func makeTokenizer() -> any SyntaxTokenizing
}

/// The languages the tokenizer knows, by their canonical names. Other names reach these through aliases
/// (see syntax-colouring#1.1); TypeScript is JavaScript with extras (syntax-colouring#1.2).
nonisolated public enum SyntaxLanguage: String, CaseIterable, Sendable {
    case swift, python, javascript, json, shell, html, css, c, cpp, objc, java, kotlin, csharp, go, rust, ruby, sql,
         yaml, diff
}

/// The colour of each token kind, in Xcode's default light and dark themes. The same table colours the source
/// pane and code blocks in the rendered pane (syntax-colouring#2.1).
nonisolated public enum SyntaxColourTable {
    public static let colours: [SyntaxTokenKind: SyntaxColour] = [
        .keyword: SyntaxColour(light: 0x9B2393, dark: 0xFF7AB2),
        .literal: SyntaxColour(light: 0x9B2393, dark: 0xFF7AB2),
        .string: SyntaxColour(light: 0xC41A16, dark: 0xFF8170),
        .comment: SyntaxColour(light: 0x5D6C79, dark: 0x7F8C98),
        .number: SyntaxColour(light: 0x1C00CF, dark: 0xD9C97C),
        .type: SyntaxColour(light: 0x0B4F79, dark: 0x5DD8FF),
        .function: SyntaxColour(light: 0x326D74, dark: 0x67B7A4),
        .attribute: SyntaxColour(light: 0x815F03, dark: 0xCC9768),
        .preprocessor: SyntaxColour(light: 0x643820, dark: 0xFD8F3F),
        .property: SyntaxColour(light: 0x3900A0, dark: 0xA167E6),
        .variable: SyntaxColour(light: 0x3900A0, dark: 0xA167E6),
        .inserted: SyntaxColour(light: 0x1A7F37, dark: 0x3FB950),
        .deleted: SyntaxColour(light: 0xCF222E, dark: 0xF85149),
    ]
}

/// Text lengths, in UTF-16 units, that change how the source pane colours (syntax-colouring#3.4, #3.5).
nonisolated public enum SyntaxColouringLimits {
    /// Texts longer than this are tokenized in the background.
    public static let backgroundTokenizingLength = 200_000
    /// Texts longer than this are left uncoloured.
    public static let maximumColouredLength = 20_000_000
}

/// The JavaScript API of the tokenizer script (`tokenizerScriptSource`), and the names the rendered page uses to
/// draw the colours.
nonisolated public enum SyntaxScriptAPI {
    /// The global object the script defines.
    public static let global = "Syntax"
    /// `Syntax.language(name) -> definition | null`: the language for a name or alias (trimmed, any case), or
    /// null when it isn't known.
    public static let language = "Syntax.language"
    /// `Syntax.tokenize(code, definition) -> [{start, end, type}]`: tokens in order, not overlapping, with
    /// `start`/`end` in UTF-16 offsets and `type` one of `Syntax.TYPES`.
    public static let tokenize = "Syntax.tokenize"
    /// `Syntax.TYPES -> [String]`: the token kinds, in the order of `SyntaxTokenKind.allCases`.
    public static let types = "Syntax.TYPES"
    /// The rendered page draws each kind as the CSS custom highlight named `syntax-<kind>`, e.g. `syntax-keyword`.
    public static let highlightNamePrefix = "syntax-"
}
