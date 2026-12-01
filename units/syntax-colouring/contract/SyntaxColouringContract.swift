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
