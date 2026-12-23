import Testing
import Foundation
import DocumentFilesContract
import DocumentFiles

// 4.8 is about a window following the text. What can be tested through the contract is the format each text has
// before and after an edit: the window's header and colours are worked out from `name` and `syntaxLanguage`, and
// the rest is a hand check (see the last two tests).

private func format(_ path: String, _ text: String) -> DocumentFormat { Unit.format(for: fileURL(path), text: text) }

private let python = DocumentFormat(name: "Python", syntaxLanguage: "python", kind: .text)
private let shell = DocumentFormat(name: "Shell Script", syntaxLanguage: "shell", kind: .text)

private func check(_ text: String, _ expected: DocumentFormat, step: String, path: String = "/p/run") {
    let actual = format(path, text)
    #expect(actual == expected, "clause 4.8: \(step): \(path) with \(String(text.debugDescription.prefix(200))): expected \(expected), got \(actual)")
}

// MARK: - 4.8 Examples

// clear-clause: document-files#4.8
@Test("document-files#4.8: /p/run goes Shell Script, Python, Plain Text as its first line is edited and then deleted, and Python again after Undo")
func followsTextExample() {
    // The Example's text, a first line alone.
    check("#!/bin/sh\n", shell, step: "as opened")
    check("#!/usr/bin/env python3\n", python, step: "first line edited")
    check("", .plainText, step: "first line deleted")
    check("#!/usr/bin/env python3\n", python, step: "Undo")
    // The same with more lines under the first.
    check("#!/bin/sh\necho hi\nexit 0\n", shell, step: "as opened, with more lines")
    check("#!/usr/bin/env python3\necho hi\nexit 0\n", python, step: "first line edited, with more lines")
    check("echo hi\nexit 0\n", .plainText, step: "first line deleted, with more lines")
    check("#!/usr/bin/env python3\necho hi\nexit 0\n", python, step: "Undo, with more lines")
    check("echo hi\nexit 0\n", .plainText, step: "Redo, with more lines")
}

// MARK: - 4.8 Must not

// clear-clause: document-files#4.8
@Test("document-files#4.8: the format follows each change of the text as it is typed and deleted, with no save or reopening in between")
func followsTextAsTyped() throws {
    let directory = try makeTemporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    // The file is on disk with its first line, and is never saved while the text changes.
    let url = directory.appendingPathComponent("run")
    let original = Data(utf8Bytes("#!/bin/sh\n"))
    try original.write(to: url)
    let typed = Array("#!/usr/bin/env python3\necho hi\n")
    let named = Array("#!/usr/bin/env python")
    // Typing one character at a time.
    for count in 0 ... typed.count {
        let text = String(typed[0 ..< count])
        let expected = count >= named.count ? python : DocumentFormat.plainText
        let actual = Unit.format(for: url, text: text)
        #expect(actual == expected, "clause 4.8: after typing \(text.debugDescription): expected \(expected), got \(actual)")
        #expect(actual == FormatOracle.format(forFileName: "run", text: text), "clause 4.8: after typing \(text.debugDescription): the reference gives \(FormatOracle.format(forFileName: "run", text: text)), got \(actual)")
    }
    // Deleting it again, one character at a time.
    for count in stride(from: typed.count, through: 0, by: -1) {
        let text = String(typed[0 ..< count])
        let expected = count >= named.count ? python : DocumentFormat.plainText
        let actual = Unit.format(for: url, text: text)
        #expect(actual == expected, "clause 4.8: after deleting back to \(text.debugDescription): expected \(expected), got \(actual)")
    }
    // The shell line typed over the Python one, a character at a time at the end of the first line.
    for (text, expected) in [("#!/bin/s", DocumentFormat.plainText), ("#!/bin/sh", shell), ("#!/bin/sh ", shell), ("#!/bin/sh -", shell), ("#!/bin/sh -x", shell), ("#!/bin/sh -x\n", shell)] {
        let actual = Unit.format(for: url, text: text)
        #expect(actual == expected, "clause 4.8: after typing \(text.debugDescription): expected \(expected), got \(actual)")
    }
    let afterwards = try Data(contentsOf: url)
    #expect(afterwards == original, "clause 4.8: the file on disk must not be needed or changed: expected \(original.count) bytes as before, got \(afterwards.count)")
}

// clear-clause: document-files#4.8
@Test("document-files#4.8: the format of a name that has an extension, is in the by-name table or is untitled stays as it is when the text changes")
func followsTextOnlyForNamesWithNoExtension() {
    let edits = ["", "#!/bin/sh\n", "#!/usr/bin/env python3\n", "echo hi\n", "#!/usr/bin/env node\nx", "", "#!/usr/bin/ruby"]
    for path in ["/p/a.txt", "/p/a.md", "/p/a.html", "/p/a.swift", "/p/Makefile", "/p/.zshrc", "/p/a.prod", "/p/Package.swift", "/p/archive.tar.gz"] {
        let first = format(path, edits[0])
        for text in edits {
            let actual = format(path, text)
            #expect(actual == first, "clause 4.8: \(path) must keep its format when the text changes: expected \(first), got \(actual) with \(text.debugDescription)")
        }
    }
    for text in edits {
        let actual = Unit.format(for: nil, text: text)
        #expect(actual == .markdown, "clause 4.8: an untitled document keeps its format when the text changes: expected Markdown, got \(actual) with \(text.debugDescription)")
    }
}

// clear-clause: document-files#4.8, document-files#4.2
@Test("document-files#4.8: an untitled document stays Markdown as its first line is typed, and takes its format from the text once it has a name")
func followsTextOnlyOnceNamed() {
    let typed = Array("#!/usr/bin/env python3\n")
    for count in 0 ... typed.count {
        let text = String(typed[0 ..< count])
        let actual = Unit.format(for: nil, text: text)
        #expect(actual == .markdown, "clause 4.8: an untitled document must stay Markdown (4.2) after typing \(text.debugDescription), got \(actual)")
    }
    let text = String(typed)
    // Saved under a name: the format is worked out again from the name and the text (4.6, 4.7).
    check(text, python, step: "saved as run", path: "/p/run")
    check(text, .plainText, step: "saved as run.txt", path: "/p/run.txt")
    check(text, .markdown, step: "saved as notes.md", path: "/p/notes.md")
    check("#!/bin/sh\n", shell, step: "saved as run, shell first line", path: "/p/run")
    // And while it is untitled again (no file), the text does not matter.
    #expect(Unit.format(for: nil, text: text) == .markdown, "clause 4.2: expected Markdown with no file, got \(Unit.format(for: nil, text: text))")
}

// clear-clause: document-files#4.8
@Test("document-files#4.8: the format is a function of the name and the text, whatever came before it")
func followsTextHasNoMemory() {
    let texts = ["#!/bin/sh\n", "#!/usr/bin/env python3\n", "", "echo hi\n", "#!/usr/bin/env node\n", "#!/usr/bin/fish"]
    var first: [String: DocumentFormat] = [:]
    for round in 0 ..< 3 {
        for text in texts.shuffled() {
            let actual = format("/p/run", text)
            if let earlier = first[text] { #expect(actual == earlier, "clause 4.8: round \(round): \(text.debugDescription) gave \(earlier) before and \(actual) now") }
            first[text] = actual
        }
    }
    #expect(first["#!/bin/sh\n"] == shell && first["#!/usr/bin/env python3\n"] == python && first[""] == .plainText, "clause 4.8: expected Shell Script, Python and Plain Text, got \(first)")
}

// MARK: - 4.8 Property

private func lineEnd(_ scalars: [Unicode.Scalar]) -> Int { scalars.firstIndex(where: { $0 == "\n" || $0 == "\r" }) ?? scalars.count }

private func makeText(_ scalars: [Unicode.Scalar]) -> String {
    var view = String.UnicodeScalarView()
    view.append(contentsOf: scalars)
    return String(view)
}

// clear-clause: document-files#4.8, document-files#4.7
@Test("document-files#4.8: property: after any of 12 edits the format is the one the text as it is gives, and Undo gives the earlier format back")
func followsTextProperty() {
    var rng = AuditSeed.generator(salt: 50)
    // The text is read as Unicode scalars (4.7), so combining marks may be typed anywhere.
    let typed: [Unicode.Scalar] = [" ", "\t", "\n", "\r", "#", "!", "/", "-", "=", ".", "0", "3", "a", "p", "y", "t", "h", "o", "n", "s", "e", "v", "b", "\u{E9}", "\u{1F389}", "\u{2028}", "\u{FEFF}", "\u{301}", "\u{308}", "\u{200D}", "\u{FE0F}"]
    var changes = 0
    var comparisons = 0
    for sequence in 0 ..< 150 {
        var scalars = Array(ShebangGenerator.text(&rng).unicodeScalars)
        var history: [(text: String, format: DocumentFormat)] = []
        for step in 0 ..< 12 {
            let before = history.last?.format
            var undone: Int?
            switch Int.random(in: 0 ..< 7, using: &rng) {
            case 0:
                scalars = Array(ShebangGenerator.firstLine(&rng).unicodeScalars) + scalars[lineEnd(scalars)...]
            case 1:
                scalars.removeSubrange(0 ..< min(lineEnd(scalars) + 1, scalars.count))
            case 2:
                scalars.insert(typed.randomElement(using: &rng)!, at: Int.random(in: 0 ... scalars.count, using: &rng))
            case 3:
                if !scalars.isEmpty {
                    let start = Int.random(in: 0 ..< scalars.count, using: &rng)
                    scalars.removeSubrange(start ..< min(scalars.count, start + Int.random(in: 1 ... 6, using: &rng)))
                }
            case 4:
                if !history.isEmpty {
                    let index = Int.random(in: 0 ..< history.count, using: &rng)
                    scalars = Array(history[index].text.unicodeScalars)
                    undone = index
                }
            case 5:
                scalars.insert(contentsOf: Array(ShebangGenerator.firstLine(&rng).unicodeScalars) + ["\n"], at: 0)
            default:
                let position = lineEnd(scalars)
                if position > 0, Bool.random(using: &rng) { scalars.remove(at: position - 1) } else { scalars.insert(typed.randomElement(using: &rng)!, at: position) }
            }
            let text = makeText(scalars)
            let actual = Unit.format(for: fileURL("/p/run"), text: text)
            let expected = FormatOracle.format(forFileName: "run", text: text)
            comparisons += 1
            #expect(actual == expected, "clause 4.8: sequence \(sequence) step \(step): \(text.debugDescription.prefix(200)): expected \(expected), got \(actual). \(AuditSeed.note)")
            if let undone { #expect(actual == history[undone].format, "clause 4.8: sequence \(sequence) step \(step): Undo to step \(undone) expected \(history[undone].format), got \(actual). \(AuditSeed.note)") }
            if let before, before != actual { changes += 1 }
            history.append((text, actual))
        }
    }
    // The edits must move the format about, or the property proves little.
    #expect(comparisons == 1800, "clause 4.8: expected 1,800 comparisons, made \(comparisons). \(AuditSeed.note)")
    #expect(changes >= 100, "clause 4.8: the generated edits changed the format only \(changes) times. \(AuditSeed.note)")
}

// MARK: - 4.8 In the running app

// clear-clause: document-files#4.8
// clear-needs: app
@Test("document-files#4.8: in the running app, clear/bin/clear opened from Markdown Studio's own folder shows the header \"Python\" and Python's colours; deleting its first line shows \"Plain Text\" and no colours, and Undo brings both back",
      .disabled("NOT RUN: needs app: open clear/bin/clear from Markdown Studio's own folder, see the source pane's header \"Python\" and the script in Python's colours; delete the first line, see \"Plain Text\" and no colours; Undo, see both back"))
func appFollowsTextExample() {
    // Hand check (4.8, second Example). Only the app puts the format, the document and the pane together.
}

// clear-clause: document-files#4.8
// clear-needs: app
@Test("document-files#4.8: in the running app, the window follows the text: the source pane's header and colours change as the first line of an extension-less file is typed, edited and deleted, with the text, the selection and the undo history kept",
      .disabled("NOT RUN: needs app: in a file with no extension, type #!/bin/sh as its first line (header \"Shell Script\", shell colours), change it to #!/usr/bin/env python3 (\"Python\"), delete the line (\"Plain Text\"); each change at once, with no save; Undo steps back through every change and the text and selection stay"))
func appWindowFollowsFormat() {
    // Hand check (4.8 Must not: wait for a save or reopening; lose the undo history, source-pane#1.8).
}
