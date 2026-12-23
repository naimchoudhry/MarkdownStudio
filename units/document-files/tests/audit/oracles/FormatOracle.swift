import Foundation
import DocumentFilesContract

/// The format tables of clauses 4.4 and 4.5, written out from the spec, and the lookup rule of 4.2, 4.3 and 4.7
/// (the interpreter step of 4.7 is in `InterpreterOracle`).
enum FormatOracle {
    struct Row {
        let keys: [String]
        let name: String
        let syntax: String?
    }

    static let extensionRows: [Row] = [
        Row(keys: ["md", "markdown", "mdown", "mkd"], name: "Markdown", syntax: nil),
        Row(keys: ["txt", "text"], name: "Plain Text", syntax: nil),
        Row(keys: ["log"], name: "Log", syntax: nil),
        Row(keys: ["csv"], name: "CSV", syntax: nil),
        Row(keys: ["tsv"], name: "TSV", syntax: nil),
        Row(keys: ["swift"], name: "Swift", syntax: "swift"),
        Row(keys: ["py", "pyw"], name: "Python", syntax: "python"),
        Row(keys: ["js", "mjs", "cjs", "jsx"], name: "JavaScript", syntax: "javascript"),
        Row(keys: ["ts", "tsx", "mts", "cts"], name: "TypeScript", syntax: "typescript"),
        Row(keys: ["json", "jsonc", "json5", "geojson"], name: "JSON", syntax: "json"),
        Row(keys: ["sh", "bash", "zsh", "command"], name: "Shell Script", syntax: "shell"),
        Row(keys: ["fish"], name: "Fish Script", syntax: "shell"),
        Row(keys: ["html", "htm"], name: "HTML", syntax: "html"),
        Row(keys: ["xhtml"], name: "XHTML", syntax: "html"),
        Row(keys: ["xml", "xsd", "xsl", "svg"], name: "XML", syntax: "xml"),
        Row(keys: ["plist", "entitlements"], name: "Property List", syntax: "plist"),
        Row(keys: ["css"], name: "CSS", syntax: "css"),
        Row(keys: ["scss"], name: "SCSS", syntax: "scss"),
        Row(keys: ["less"], name: "Less", syntax: "less"),
        Row(keys: ["c"], name: "C", syntax: "c"),
        Row(keys: ["h"], name: "C Header", syntax: "c"),
        Row(keys: ["cpp", "cc", "cxx", "c++"], name: "C++", syntax: "cpp"),
        Row(keys: ["hpp", "hh", "hxx"], name: "C++ Header", syntax: "cpp"),
        Row(keys: ["m"], name: "Objective-C", syntax: "objc"),
        Row(keys: ["mm"], name: "Objective-C++", syntax: "objc"),
        Row(keys: ["java"], name: "Java", syntax: "java"),
        Row(keys: ["kt", "kts"], name: "Kotlin", syntax: "kotlin"),
        Row(keys: ["cs"], name: "C#", syntax: "csharp"),
        Row(keys: ["go"], name: "Go", syntax: "go"),
        Row(keys: ["rs"], name: "Rust", syntax: "rust"),
        Row(keys: ["rb", "rake", "gemspec"], name: "Ruby", syntax: "ruby"),
        Row(keys: ["sql"], name: "SQL", syntax: "sql"),
        Row(keys: ["yaml", "yml"], name: "YAML", syntax: "yaml"),
        Row(keys: ["diff", "patch"], name: "Diff", syntax: "diff"),
        Row(keys: ["toml"], name: "TOML", syntax: nil),
        Row(keys: ["ini", "cfg", "conf"], name: "Config", syntax: nil),
        Row(keys: ["env"], name: "Environment", syntax: "shell"),
    ]

    static let nameRows: [Row] = [
        Row(keys: [".zshrc", ".zprofile", ".zshenv", ".zlogin", ".zlogout", ".bashrc", ".bash_profile", ".bash_login", ".bash_logout", ".profile", ".aliases", ".env"], name: "Shell Script", syntax: "shell"),
        Row(keys: ["makefile"], name: "Makefile", syntax: "shell"),
        Row(keys: ["dockerfile"], name: "Dockerfile", syntax: "shell"),
        Row(keys: ["gemfile", "podfile"], name: "Ruby", syntax: "ruby"),
        Row(keys: ["package.swift"], name: "Swift", syntax: "swift"),
        Row(keys: [".gitignore", ".gitattributes", ".gitconfig", ".editorconfig", ".npmrc"], name: "Config", syntax: nil),
    ]

    static let allExtensions: [String] = extensionRows.flatMap(\.keys)
    static let allNames: [String] = nameRows.flatMap(\.keys)

    static func kind(forExtension ext: String) -> DocumentKind {
        switch ext {
        case "md", "markdown", "mdown", "mkd": .markdown
        case "html", "htm": .html
        default: .text
        }
    }

    static func format(forExtension ext: String) -> DocumentFormat {
        let key = ext.lowercased()
        guard let row = extensionRows.first(where: { $0.keys.contains(key) }) else {
            return DocumentFormat(name: "Plain Text", syntaxLanguage: nil, kind: .text)
        }
        return DocumentFormat(name: row.name, syntaxLanguage: row.syntax, kind: kind(forExtension: key))
    }

    /// Clause 4.7: the whole name first, then the extension, ignoring case; for a name with no extension, the
    /// interpreter the text's first line names; else Plain Text. `text` matters only for a name with no extension
    /// that isn't in the by-name table.
    static func format(forFileName fileName: String, text: String = "") -> DocumentFormat {
        let lower = fileName.lowercased()
        if let row = nameRows.first(where: { $0.keys.contains(lower) }) {
            return DocumentFormat(name: row.name, syntaxLanguage: row.syntax, kind: .text)
        }
        let ext = (fileName as NSString).pathExtension
        if !ext.isEmpty { return format(forExtension: ext) }
        return InterpreterOracle.format(forText: text) ?? DocumentFormat(name: "Plain Text", syntaxLanguage: nil, kind: .text)
    }
}
