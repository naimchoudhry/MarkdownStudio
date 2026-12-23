import Testing
import Foundation
import DocumentFilesContract
import DocumentFiles

private func format(_ path: String, text: String = "") -> DocumentFormat { Unit.format(for: fileURL(path), text: text) }

private func randomCase(_ text: String, _ rng: inout SplitMix64) -> String {
    String(text.map { Bool.random(using: &rng) ? Character($0.uppercased()) : Character($0.lowercased()) })
}

// MARK: - 4.7 Format from the file name (the interpreter line is in Interpreters.swift)

// clear-clause: document-files#4.7
@Test("document-files#4.7: /p/Package.swift is Swift (by name)")
func formatPackageSwift() {
    #expect(format("/p/Package.swift") == DocumentFormat(name: "Swift", syntaxLanguage: "swift", kind: .text), "clause 4.7: expected Swift, got \(format("/p/Package.swift"))")
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: /p/NOTES.MD is Markdown")
func formatUppercaseMarkdown() {
    #expect(format("/p/NOTES.MD") == .markdown, "clause 4.7: expected Markdown, got \(format("/p/NOTES.MD"))")
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: README and archive.tar.gz are Plain Text")
func formatPlainTextExamples() {
    #expect(format("/p/README") == .plainText, "clause 4.7: README expected Plain Text, got \(format("/p/README"))")
    #expect(format("/p/archive.tar.gz") == .plainText, "clause 4.7: archive.tar.gz expected Plain Text, got \(format("/p/archive.tar.gz"))")
    #expect(format("/p/foo.test.swift") == DocumentFormat(name: "Swift", syntaxLanguage: "swift", kind: .text), "clause 4.7: only the last extension counts, foo.test.swift expected Swift, got \(format("/p/foo.test.swift"))")
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: the whole name is tried before the extension, and case is ignored for both")
func formatNameBeforeExtension() {
    #expect(format("/p/package.SWIFT") == DocumentFormat(name: "Swift", syntaxLanguage: "swift", kind: .text), "clause 4.7: got \(format("/p/package.SWIFT"))")
    #expect(format("/p/PACKAGE.swift").name == "Swift", "clause 4.7: got \(format("/p/PACKAGE.swift"))")
    #expect(format("/p/.ENV") == DocumentFormat(name: "Shell Script", syntaxLanguage: "shell", kind: .text), "clause 4.7: .ENV by name, got \(format("/p/.ENV"))")
    #expect(format("/p/data.CSV").name == "CSV", "clause 4.7: extension case ignored, got \(format("/p/data.CSV"))")
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: only the text given counts, not the file's contents on disk, and the file is left as it was")
func formatUsesTheGivenText() throws {
    let directory = try makeTemporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let python = "#!/usr/bin/env python3\nimport os\n"
    let html = "<html><body># not swift</body></html>\n"
    // A name with an extension is never changed by the text, whatever the file holds.
    let swiftURL = directory.appendingPathComponent("thing.swift")
    try Data(utf8Bytes(html)).write(to: swiftURL)
    // A name with no extension takes its format from the text it is given, not from the file on disk.
    let runURL = directory.appendingPathComponent("run")
    try Data(utf8Bytes(python)).write(to: runURL)
    let plainURL = directory.appendingPathComponent("plain")
    try Data(utf8Bytes("just text\n")).write(to: plainURL)
    let absentURL = directory.appendingPathComponent("absent")
    let listing = try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
    let before = try [swiftURL, runURL, plainURL].map { try Data(contentsOf: $0) }
    let beforeDates = try [swiftURL, runURL, plainURL].map { try FileManager.default.attributesOfItem(atPath: $0.path)[.modificationDate] as? Date }
    let swift = DocumentFormat(name: "Swift", syntaxLanguage: "swift", kind: .text)
    let pythonFormat = DocumentFormat(name: "Python", syntaxLanguage: "python", kind: .text)
    let shell = DocumentFormat(name: "Shell Script", syntaxLanguage: "shell", kind: .text)
    #expect(Unit.format(for: swiftURL, text: html) == swift, "clause 4.7: thing.swift expected Swift, got \(Unit.format(for: swiftURL, text: html))")
    #expect(Unit.format(for: swiftURL, text: python) == swift, "clause 4.7: thing.swift with a Python first line expected Swift, got \(Unit.format(for: swiftURL, text: python))")
    #expect(Unit.format(for: runURL, text: "plain\n") == .plainText, "clause 4.7: run, holding Python on disk but given plain text, expected Plain Text, got \(Unit.format(for: runURL, text: "plain\n"))")
    #expect(Unit.format(for: runURL, text: "#!/bin/sh\n") == shell, "clause 4.7: run given a shell first line expected Shell Script, got \(Unit.format(for: runURL, text: "#!/bin/sh\n"))")
    #expect(Unit.format(for: plainURL, text: python) == pythonFormat, "clause 4.7: plain, holding plain text on disk but given a Python first line, expected Python, got \(Unit.format(for: plainURL, text: python))")
    #expect(Unit.format(for: absentURL, text: python) == pythonFormat, "clause 4.7: a file that isn't on disk is judged by its name and the text given, expected Python, got \(Unit.format(for: absentURL, text: python))")
    #expect(Unit.format(for: runURL, text: python) == Unit.format(for: absentURL, text: python), "clause 4.7: the same name and text give the same format, on disk or not")
    // A folder is judged by its name and the text given too.
    let folder = directory.appendingPathComponent("folder.swift", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    #expect(Unit.format(for: folder, text: "").name == "Swift", "clause 4.7: expected Swift for a folder named folder.swift, got \(Unit.format(for: folder, text: ""))")
    // Nothing is changed or added by working out a format.
    let afterFolder = try FileManager.default.contentsOfDirectory(atPath: directory.path).sorted()
    #expect(afterFolder == (listing + ["folder.swift"]).sorted(), "clause 4.7: the folder's files changed: expected \(listing + ["folder.swift"]), got \(afterFolder)")
    #expect(try [swiftURL, runURL, plainURL].map { try Data(contentsOf: $0) } == before, "clause 4.7: a file's contents changed")
    let afterDates = try [swiftURL, runURL, plainURL].map { try FileManager.default.attributesOfItem(atPath: $0.path)[.modificationDate] as? Date }
    #expect(afterDates == beforeDates, "clause 4.7: a file was modified")
}

// clear-clause: document-files#4.7, document-files#4.4, document-files#4.5, document-files#4.3
@Test("document-files#4.7: property: format(for:text:) agrees with the reference tables for generated names, in any case")
func formatProperty() {
    var rng = AuditSeed.generator(salt: 47)
    let letters = Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 _-")
    func base() -> String {
        let count = Int.random(in: 1 ... 8, using: &rng)
        return "x" + String((0 ..< count).map { _ in letters.randomElement(using: &rng)! })
    }
    let junkExtensions = ["rtf", "doc", "pdf", "gz", "bak", "lock", "mdx", "php", "jsonl", "yaml2", "m4", "tex", "r", "pl", "lua", ""]
    for iteration in 0 ..< 600 {
        let name: String
        switch iteration % 6 {
        case 0: name = randomCase(FormatOracle.allNames.randomElement(using: &rng)!, &rng)
        case 1: name = base() + "." + randomCase(FormatOracle.allExtensions.randomElement(using: &rng)!, &rng)
        case 2: name = base() + "." + junkExtensions.randomElement(using: &rng)!
        case 3: name = base()
        case 4: name = FormatOracle.allNames.randomElement(using: &rng)! + [".bak", "x", ".swift", ".md"].randomElement(using: &rng)!
        default: name = ["x", "my", "."].randomElement(using: &rng)! + FormatOracle.allNames.randomElement(using: &rng)!
        }
        let directory = ["/p/", "/Users/sam/Notes/", "/a b/c.md/", "/"].randomElement(using: &rng)!
        let actual = format(directory + name)
        let expected = FormatOracle.format(forFileName: name)
        #expect(actual == expected, "clauses 4.7/4.4/4.5: \(directory + name): expected \(expected), got \(actual). \(AuditSeed.note)")
    }
}

// MARK: - 4.2 Untitled documents

// clear-clause: document-files#4.2
@Test("document-files#4.2: format(for: nil, text:) is Markdown with a rendered pane")
func formatNilIsMarkdown() {
    let actual = Unit.format(for: nil, text: "")
    #expect(actual == DocumentFormat.markdown, "clause 4.2: expected Markdown, got \(actual)")
    #expect(actual.kind == .markdown && actual.hasRenderedPane, "clause 4.2: expected kind markdown with a rendered pane, got \(actual)")
    #expect(actual != .plainText, "clause 4.2: an untitled document must not be Plain Text")
}

// clear-clause: document-files#4.2
@Test("document-files#4.2: format(for: nil, text:) is Markdown, whatever the text, \"#!/bin/sh\" among them")
func formatNilIsMarkdownWhateverTheText() {
    #expect(Unit.format(for: nil, text: "#!/bin/sh") == DocumentFormat.markdown, "clause 4.2: \"#!/bin/sh\" expected Markdown, got \(Unit.format(for: nil, text: "#!/bin/sh"))")
    for text in ["", "#!/bin/sh\n", "#!/usr/bin/env python3\nimport os\n", "#!python3", "<html></html>", "# Title\n", "plain words", "\n#!/bin/sh"] {
        let actual = Unit.format(for: nil, text: text)
        #expect(actual == DocumentFormat.markdown, "clause 4.2: \(text.debugDescription) expected Markdown, got \(actual)")
    }
}

// clear-clause: document-files#4.2
@Test("document-files#4.2: an untitled document is never Plain Text or a language, whatever interpreter its first line names")
func formatNilNeverTakenForAScript() {
    for interpreter in InterpreterOracle.allInterpreters {
        for line in ["#!/bin/\(interpreter)", "#!/usr/bin/env \(interpreter)", "#!\(interpreter)3.12 -u", "#! /usr/bin/env -S LANG=C \(interpreter)"] {
            let actual = Unit.format(for: nil, text: line + "\n")
            #expect(actual == DocumentFormat.markdown && actual.hasRenderedPane, "clause 4.2: \(line.debugDescription) in an untitled document expected Markdown with a rendered pane, got \(actual)")
        }
    }
}

// clear-clause: document-files#4.2
@Test("document-files#4.2: property: an untitled document is Markdown for 300 generated texts")
func formatNilProperty() {
    var rng = AuditSeed.generator(salt: 42)
    for iteration in 0 ..< 300 {
        let text = iteration % 2 == 0 ? ShebangGenerator.text(&rng) : TextGenerator.string(&rng, maxCount: 80)
        let actual = Unit.format(for: nil, text: text)
        #expect(actual == DocumentFormat.markdown, "clause 4.2: iteration \(iteration): \(text.debugDescription) expected Markdown, got \(actual). \(AuditSeed.note)")
    }
}

// MARK: - 4.3 Kinds

// clear-clause: document-files#4.3
@Test("document-files#4.3: page.htm is HTML, syntax html, kind html, with a rendered pane")
func formatHTM() {
    let actual = format("/p/page.htm")
    #expect(actual == DocumentFormat(name: "HTML", syntaxLanguage: "html", kind: .html), "clause 4.3: expected HTML/html/html, got \(actual)")
    #expect(actual.hasRenderedPane, "clause 4.3: page.htm must have a rendered pane")
    #expect(format("/p/page.html") == DocumentFormat.html, "clause 4.3: page.html expected DocumentFormat.html, got \(format("/p/page.html"))")
}

// clear-clause: document-files#4.3
@Test("document-files#4.3: page.xhtml is XHTML, syntax html, kind text")
func formatXHTML() {
    let actual = format("/p/page.xhtml")
    #expect(actual == DocumentFormat(name: "XHTML", syntaxLanguage: "html", kind: .text), "clause 4.3: expected XHTML/html/text, got \(actual)")
    #expect(!actual.hasRenderedPane, "clause 4.3: XHTML must have no rendered pane")
}

// clear-clause: document-files#4.3
@Test("document-files#4.3: Markdown files are kind markdown, HTML kind html, everything else kind text with no rendered pane")
func formatKinds() {
    for ext in ["md", "markdown", "mdown", "mkd"] {
        let actual = format("/p/a.\(ext)")
        #expect(actual.kind == .markdown && actual.hasRenderedPane, "clause 4.3: .\(ext) expected markdown with rendered pane, got \(actual)")
    }
    for ext in ["html", "htm", "HTML", "Htm"] {
        let actual = format("/p/a.\(ext)")
        #expect(actual.kind == .html && actual.hasRenderedPane, "clause 4.3: .\(ext) expected html with rendered pane, got \(actual)")
    }
    for ext in FormatOracle.allExtensions where !["md", "markdown", "mdown", "mkd", "html", "htm"].contains(ext) {
        let actual = format("/p/a.\(ext)")
        #expect(actual.kind == .text && !actual.hasRenderedPane, "clause 4.3: .\(ext) expected text with no rendered pane, got \(actual)")
    }
    for name in FormatOracle.allNames {
        let actual = format("/p/\(name)")
        #expect(actual.kind == .text && !actual.hasRenderedPane, "clause 4.3: \(name) expected text, got \(actual)")
    }
}

// clear-clause: document-files#4.3
@Test("document-files#4.3: XML, SVG and XHTML files never get a rendered pane")
func formatNoRenderedPaneForXML() {
    for ext in ["xml", "svg", "xhtml", "xsd", "xsl", "plist", "XML", "SVG"] {
        let actual = format("/p/a.\(ext)")
        #expect(!actual.hasRenderedPane && actual.kind == .text, "clause 4.3: .\(ext) must not have a rendered pane, got \(actual)")
    }
}

// MARK: - 4.4 Extension table

// clear-clause: document-files#4.4
@Test("document-files#4.4: every extension in the table maps to its name and syntax language, in any case")
func formatExtensionTable() {
    for row in FormatOracle.extensionRows {
        for ext in row.keys {
            for spelled in [ext, ext.uppercased()] {
                let actual = format("/p/file.\(spelled)")
                let expected = FormatOracle.format(forExtension: ext)
                #expect(actual == expected, "clause 4.4: .\(spelled) expected \(expected), got \(actual)")
                #expect(actual.name == row.name && actual.syntaxLanguage == row.syntax, "clause 4.4: .\(spelled) expected \(row.name)/\(String(describing: row.syntax)), got \(actual.name)/\(String(describing: actual.syntaxLanguage))")
            }
        }
    }
}

// clear-clause: document-files#4.4
@Test("document-files#4.4: main.CPP is C++ (cpp), data.geojson is JSON (json), notes.rtf is Plain Text (none)")
func formatExtensionExamples() {
    #expect(format("/p/main.CPP") == DocumentFormat(name: "C++", syntaxLanguage: "cpp", kind: .text), "clause 4.4: main.CPP got \(format("/p/main.CPP"))")
    #expect(format("/p/data.geojson") == DocumentFormat(name: "JSON", syntaxLanguage: "json", kind: .text), "clause 4.4: data.geojson got \(format("/p/data.geojson"))")
    #expect(format("/p/notes.rtf") == DocumentFormat(name: "Plain Text", syntaxLanguage: nil, kind: .text), "clause 4.4: notes.rtf got \(format("/p/notes.rtf"))")
}

// clear-clause: document-files#4.4
@Test("document-files#4.4: any extension not in the table is Plain Text with no syntax language")
func formatUnlistedExtensions() {
    var rng = AuditSeed.generator(salt: 44)
    let fixed = ["rtf", "doc", "docx", "pdf", "gz", "tar", "zip", "php", "lua", "vue", "jsonl", "mdx", "markdn", "htmlx", "pl", "r", "tex", "ini2", "yaml2", "swiftx", "xs", "ps1", "dart", "scala", "lock", "mm2", "c2"]
    var extensions = fixed
    let alphabet = Array("abcdefghijklmnopqrstuvwxyz0123456789")
    while extensions.count < 200 {
        let candidate = String((0 ..< Int.random(in: 1 ... 9, using: &rng)).map { _ in alphabet.randomElement(using: &rng)! })
        if !FormatOracle.allExtensions.contains(candidate) { extensions.append(candidate) }
    }
    for ext in extensions {
        let actual = format("/p/file.\(ext)")
        #expect(actual == .plainText && actual.syntaxLanguage == nil, "clause 4.4: .\(ext) expected Plain Text, got \(actual). \(AuditSeed.note)")
    }
    #expect(format("/p/file.") == .plainText, "clause 4.4: a trailing dot has no extension, got \(format("/p/file."))")
}

// MARK: - 4.5 Whole-name table

// clear-clause: document-files#4.5
@Test("document-files#4.5: every whole name in the table maps to its format, in any case, before the extension")
func formatNameTable() {
    for row in FormatOracle.nameRows {
        for key in row.keys {
            for spelled in [key, key.uppercased(), key.capitalized] {
                let actual = format("/home/\(spelled)")
                #expect(actual.name == row.name && actual.syntaxLanguage == row.syntax && actual.kind == .text, "clause 4.5: \(spelled) expected \(row.name)/\(String(describing: row.syntax)), got \(actual)")
            }
        }
    }
}

// clear-clause: document-files#4.5
@Test("document-files#4.5: /home/.env is Shell Script (by name), /home/prod.env is Environment (by extension)")
func formatEnvExamples() {
    #expect(format("/home/.env") == DocumentFormat(name: "Shell Script", syntaxLanguage: "shell", kind: .text), "clause 4.5: .env got \(format("/home/.env"))")
    #expect(format("/home/prod.env") == DocumentFormat(name: "Environment", syntaxLanguage: "shell", kind: .text), "clause 4.5: prod.env got \(format("/home/prod.env"))")
}

// clear-clause: document-files#4.5
@Test("document-files#4.5: Makefile is Makefile (shell), Makefile.bak is Plain Text")
func formatMakefileExamples() {
    #expect(format("/p/Makefile") == DocumentFormat(name: "Makefile", syntaxLanguage: "shell", kind: .text), "clause 4.5: Makefile got \(format("/p/Makefile"))")
    #expect(format("/p/Makefile.bak") == .plainText, "clause 4.5: Makefile.bak got \(format("/p/Makefile.bak"))")
}

// clear-clause: document-files#4.5
@Test("document-files#4.5: .GITIGNORE is Config with no syntax language")
func formatGitignoreExample() {
    #expect(format("/p/.GITIGNORE") == DocumentFormat(name: "Config", syntaxLanguage: nil, kind: .text), "clause 4.5: .GITIGNORE got \(format("/p/.GITIGNORE"))")
}

// clear-clause: document-files#4.5
@Test("document-files#4.5: a whole-name rule is not applied to a name that only ends or starts with it")
func formatNameOnlyEndsWithRule() {
    let notRules = [
        "my.zshrc", "xmakefile", "Makefile.bak", "mydockerfile", "Dockerfile.dev", "notGemfile", "Gemfile.lock",
        "Podfile.lock", "Package.swift.bak", "xpackage.swift.txt", "a.gitignore", "my.gitignore", ".gitignore.old",
        ".bashrc.bak", "x.profile", "..zshrc", "pre.aliases",
    ]
    for name in notRules {
        let actual = format("/p/\(name)")
        #expect(actual == FormatOracle.format(forFileName: name), "clause 4.5: \(name) expected \(FormatOracle.format(forFileName: name)), got \(actual)")
        #expect(actual == .plainText, "clause 4.5: \(name) expected Plain Text, got \(actual)")
    }
}

// MARK: - 4.6 Format follows the name

// clear-clause: document-files#4.6
@Test("document-files#4.6: an untitled document (Markdown, two panes) saved as notes.txt is Plain Text, one pane")
func formatAfterSaveAs() {
    let before = Unit.format(for: nil, text: "")
    #expect(before == .markdown && before.hasRenderedPane, "clause 4.6: untitled expected Markdown with two panes, got \(before)")
    let after = format("/Users/sam/notes.txt")
    #expect(after == .plainText && !after.hasRenderedPane, "clause 4.6: expected Plain Text with one pane, got \(after)")
}

// clear-clause: document-files#4.6
@Test("document-files#4.6: renaming gives the new name's format, with no memory of the old one")
func formatAfterRename() {
    let names = ["a.md", "a.txt", "a.html", "a.swift", "a.md", "Makefile", "a.xhtml", "a.md", "a"]
    var seen: [String: DocumentFormat] = [:]
    for name in names {
        let actual = format("/p/\(name)")
        let expected = FormatOracle.format(forFileName: name)
        #expect(actual == expected, "clause 4.6: after moving to \(name) expected \(expected), got \(actual)")
        if let earlier = seen[name] { #expect(earlier == actual, "clause 4.6: \(name) changed format between calls: \(earlier) then \(actual)") }
        seen[name] = actual
    }
    #expect(format("/p/a.md") != format("/p/a.txt"), "clause 4.6: .md and .txt must differ")
    #expect(format("/a/x.md") == format("/b/other/x.md"), "clause 4.6: the folder must not matter")
}

// clear-clause: document-files#4.6, document-files#4.7
@Test("document-files#4.6: renaming run.txt to run works the format out again from the new name and the text, and back")
func formatAfterRenameWithText() {
    let text = "#!/usr/bin/env python3\nimport os\n"
    #expect(format("/p/run.txt", text: text) == .plainText, "clause 4.6: run.txt expected Plain Text, got \(format("/p/run.txt", text: text))")
    #expect(format("/p/run", text: text) == DocumentFormat(name: "Python", syntaxLanguage: "python", kind: .text), "clause 4.6: after renaming to run expected Python, got \(format("/p/run", text: text))")
    #expect(format("/p/run.txt", text: text) == .plainText, "clause 4.6: after renaming back to run.txt expected Plain Text, got \(format("/p/run.txt", text: text))")
    #expect(format("/p/run.sh", text: text) == DocumentFormat(name: "Shell Script", syntaxLanguage: "shell", kind: .text), "clause 4.6: after renaming to run.sh expected Shell Script, got \(format("/p/run.sh", text: text))")
    // An untitled document (Markdown) saved as run, with a shell first line: its format is worked out again from the new name.
    #expect(Unit.format(for: nil, text: "#!/bin/sh\n") == .markdown, "clause 4.6: untitled expected Markdown, got \(Unit.format(for: nil, text: "#!/bin/sh\n"))")
    #expect(format("/p/run", text: "#!/bin/sh\n").name == "Shell Script", "clause 4.6: saved as run expected Shell Script, got \(format("/p/run", text: "#!/bin/sh\n"))")
}

// clear-clause: document-files#4.6
@Test("document-files#4.6: the window follows the new format when a document is saved under or renamed to another name", .disabled("BACKLOG: needs a UI scenario test"))
func windowFollowsFormat() {
    // Scenario (document-window#1.6): new untitled document shows two panes; Save As notes.txt; the same window
    // now shows one source pane. Rename a saved .txt to .md in Finder; the window grows a rendered pane.
}
