// clear-implements: document-files#4.7
import DocumentFilesContract

/// The program that a script's `#!` first line names, as the system reads it, for files whose name says nothing
/// about what they hold.
enum ScriptInterpreter {
    /// The format of the interpreter that `text`'s first line names; nil when it names none, or one not in the table.
    static func format(ofScript text: String) -> DocumentFormat? {
        name(inFirstLineOf: text).flatMap { formats[$0] }
    }

    /// `python` for `#!/usr/bin/env python3`: the first word's last path component, or what `env` is asked to run,
    /// without its version. Reads the first line only, as the window asks at every edit.
    private static func name(inFirstLineOf text: String) -> String? {
        // As Unicode scalars, since a carriage return and line feed are one Character.
        let scalars = text.unicodeScalars
        guard scalars.starts(with: "#!".unicodeScalars) else { return nil }
        var words = scalars.dropFirst(2).prefix { $0 != "\n" && $0 != "\r" }[...]

        func nextWord() -> Substring.UnicodeScalarView? {
            words = words.drop(while: isBlank)
            let word = words.prefix { !isBlank($0) }
            words = words[word.endIndex...]
            return word.isEmpty ? nil : word
        }

        guard var program = nextWord().map(lastPathComponent) else { return nil }
        if program == "env" {
            var word = nextWord()
            while let option = word, option.first == "-" || option.contains("=") { word = nextWord() }
            guard let word else { return nil }
            program = lastPathComponent(word)
        }
        while let last = program.last, "0123456789.".contains(last) { program.removeLast() }
        return program
    }

    private static func isBlank(_ scalar: Unicode.Scalar) -> Bool { scalar == " " || scalar == "\t" }

    private static func lastPathComponent(_ word: Substring.UnicodeScalarView) -> String {
        String(word.lastIndex(of: "/").map { word[word.index(after: $0)...] } ?? word)
    }

    private static let formats: [String: DocumentFormat] = {
        let shell = DocumentFormat(name: "Shell Script", syntaxLanguage: "shell", kind: .text)
        return [
            "python": DocumentFormat(name: "Python", syntaxLanguage: "python", kind: .text),
            "sh": shell, "bash": shell, "zsh": shell, "dash": shell, "ksh": shell,
            "fish": DocumentFormat(name: "Fish Script", syntaxLanguage: "shell", kind: .text),
            "node": DocumentFormat(name: "JavaScript", syntaxLanguage: "javascript", kind: .text),
            "ruby": DocumentFormat(name: "Ruby", syntaxLanguage: "ruby", kind: .text),
            "swift": DocumentFormat(name: "Swift", syntaxLanguage: "swift", kind: .text),
        ]
    }()
}
