import Foundation
import DocumentFilesContract

/// The interpreter step of clause 4.7, written out from the clause alone: slow and literal, on Unicode scalars.
/// A first line ends at the first line feed or carriage return; it names an interpreter only when it starts with
/// `#!`; the interpreter is the first word after that (words are parted by spaces and tabs), or, when that word's
/// last path component is `env`, the first word after it that neither starts with `-` nor holds `=`; it is that
/// word's last path component without the digits and dots at its end, matched with its case.
enum InterpreterOracle {
    struct Row {
        let interpreters: [String]
        let format: DocumentFormat
    }

    static let rows: [Row] = [
        Row(interpreters: ["python"], format: DocumentFormat(name: "Python", syntaxLanguage: "python", kind: .text)),
        Row(interpreters: ["sh", "bash", "zsh", "dash", "ksh"], format: DocumentFormat(name: "Shell Script", syntaxLanguage: "shell", kind: .text)),
        Row(interpreters: ["fish"], format: DocumentFormat(name: "Fish Script", syntaxLanguage: "shell", kind: .text)),
        Row(interpreters: ["node"], format: DocumentFormat(name: "JavaScript", syntaxLanguage: "javascript", kind: .text)),
        Row(interpreters: ["ruby"], format: DocumentFormat(name: "Ruby", syntaxLanguage: "ruby", kind: .text)),
        Row(interpreters: ["swift"], format: DocumentFormat(name: "Swift", syntaxLanguage: "swift", kind: .text)),
    ]

    static let allInterpreters: [String] = rows.flatMap(\.interpreters)
    static let allFormats: [DocumentFormat] = rows.map(\.format)

    /// The scalars of the text before its first line feed or carriage return.
    static func firstLine(of text: String) -> [Unicode.Scalar] {
        var line: [Unicode.Scalar] = []
        for scalar in text.unicodeScalars {
            if scalar == "\n" || scalar == "\r" { break }
            line.append(scalar)
        }
        return line
    }

    /// The words of scalars, parted by spaces and tabs only.
    static func words(of scalars: [Unicode.Scalar]) -> [[Unicode.Scalar]] {
        var result: [[Unicode.Scalar]] = []
        var current: [Unicode.Scalar] = []
        for scalar in scalars {
            if scalar == " " || scalar == "\t" {
                if !current.isEmpty { result.append(current) }
                current = []
            } else {
                current.append(scalar)
            }
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    /// What follows the last "/" of a word (all of it when there is none).
    static func lastComponent(of word: [Unicode.Scalar]) -> [Unicode.Scalar] {
        var component: [Unicode.Scalar] = []
        for scalar in word {
            if scalar == "/" { component = [] } else { component.append(scalar) }
        }
        return component
    }

    static func string(_ scalars: [Unicode.Scalar]) -> String {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        return String(view)
    }

    /// The interpreter the text's first line names, or nil when it names none.
    static func interpreter(inText text: String) -> String? {
        let line = firstLine(of: text)
        guard line.count >= 2, line[0] == "#", line[1] == "!" else { return nil }
        let words = words(of: Array(line.dropFirst(2)))
        guard let first = words.first else { return nil }
        var chosen = first
        if string(lastComponent(of: first)) == "env" {
            var found: [Unicode.Scalar]?
            for word in words.dropFirst() where word.first != "-" && !word.contains("=") {
                found = word
                break
            }
            guard let next = found else { return nil }
            chosen = next
        }
        var component = lastComponent(of: chosen)
        while let last = component.last, last == "." || (last.value >= 0x30 && last.value <= 0x39) { component.removeLast() }
        return string(component)
    }

    /// The format of the interpreter the text's first line names, if it is in the table.
    static func format(forText text: String) -> DocumentFormat? {
        guard let name = interpreter(inText: text) else { return nil }
        return rows.first(where: { $0.interpreters.contains(name) })?.format
    }
}
