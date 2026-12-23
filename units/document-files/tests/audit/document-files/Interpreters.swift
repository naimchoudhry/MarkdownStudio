import Testing
import Foundation
import DocumentFilesContract
import DocumentFiles

private func format(_ path: String, _ text: String) -> DocumentFormat { Unit.format(for: fileURL(path), text: text) }

private let python = DocumentFormat(name: "Python", syntaxLanguage: "python", kind: .text)
private let shell = DocumentFormat(name: "Shell Script", syntaxLanguage: "shell", kind: .text)
private let fish = DocumentFormat(name: "Fish Script", syntaxLanguage: "shell", kind: .text)
private let javascript = DocumentFormat(name: "JavaScript", syntaxLanguage: "javascript", kind: .text)
private let ruby = DocumentFormat(name: "Ruby", syntaxLanguage: "ruby", kind: .text)
private let swift = DocumentFormat(name: "Swift", syntaxLanguage: "swift", kind: .text)

/// Checks that `text` in the file `path` has the format `expected`, and has no rendered pane when it is a text format.
private func check(_ path: String, _ text: String, _ expected: DocumentFormat, clause: String = "4.7") {
    let actual = format(path, text)
    let shown = String(text.debugDescription.prefix(200))
    #expect(actual == expected, "clause \(clause): \(path) with \(shown): expected \(expected), got \(actual)")
    #expect(actual.hasRenderedPane == (expected.kind != .text), "clause \(clause): \(path) with \(shown): rendered pane expected \(expected.kind != .text), got \(actual.hasRenderedPane)")
}

/// Every form that names `interpreter`, each with the line ends and a second line after it.
private func interpreterLines(_ interpreter: String) -> [String] {
    ["#!/bin/\(interpreter)", "#!/usr/bin/\(interpreter)", "#!\(interpreter)", "#! /usr/local/bin/\(interpreter) -x", "#!\t/opt/homebrew/bin/\(interpreter)\t-e",
     "#!/usr/bin/env \(interpreter)", "#!/usr/bin/env \(interpreter) -u", "#!env \(interpreter)", "#!/bin/env \(interpreter)", "#!/usr/bin/env -S \(interpreter)"]
}

private func checkRow(_ interpreters: [String], _ expected: DocumentFormat) {
    for interpreter in interpreters {
        for line in interpreterLines(interpreter) {
            for ending in ["", "\n", "\r\nrest of the file\n"] {
                for path in ["/p/run", "/Users/sam/bin/tool"] { check(path, line + ending, expected) }
            }
        }
    }
}

// MARK: - 4.7 Examples

// clear-clause: document-files#4.7
@Test("document-files#4.7: /p/README with \"Read me\\n\" or \"\" is Plain Text")
func interpreterReadme() {
    check("/p/README", "Read me\n", .plainText)
    check("/p/README", "", .plainText)
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: /p/Package.swift, /p/NOTES.MD and /p/archive.tar.gz keep the format of their name with any text")
func nameFormatsIgnoreText() {
    let texts = ["", "Read me\n", "#!/usr/bin/env python3\nimport os\n", "#!/bin/sh\n", "#!python3", "<html></html>\n", "# Title\n"]
    for text in texts {
        check("/p/Package.swift", text, swift)
        check("/p/NOTES.MD", text, .markdown)
        check("/p/archive.tar.gz", text, .plainText)
    }
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: /p/clear with an env python3 first line is Python, \"python\", kind text")
func interpreterClearIsPython() {
    let actual = format("/p/clear", "#!/usr/bin/env python3\nimport os\n")
    #expect(actual == DocumentFormat(name: "Python", syntaxLanguage: "python", kind: .text), "clause 4.7: expected Python/python/text, got \(actual)")
    #expect(actual.name == "Python" && actual.syntaxLanguage == "python" && actual.kind == .text, "clause 4.7: expected Python, python, text, got \(actual.name), \(String(describing: actual.syntaxLanguage)), \(actual.kind)")
    #expect(!actual.hasRenderedPane, "clause 4.7: a Python script must have no rendered pane, got \(actual)")
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: /p/run by its first line: shell, Python and JavaScript lines, and the lines that name nothing")
func interpreterRunByFirstLine() {
    for line in ["#!/bin/zsh -f", "#! /bin/sh", "#!/bin/sh python"] {
        check("/p/run", line, shell)
        check("/p/run", line + "\necho hi\n", shell)
    }
    for line in ["#!/usr/bin/env -S LANG=C python3.12 -u", "#!python3"] {
        check("/p/run", line, python)
        check("/p/run", line + "\nimport os\n", python)
    }
    check("/p/run", "#!/usr/bin/env node", javascript)
    check("/p/run", "#!/usr/bin/env node\nconsole.log(1)\n", javascript)
    for line in ["#!/usr/bin/perl", "#!/usr/bin/env", "#!/bin/BASH", "#!", " #!/bin/sh"] {
        check("/p/run", line, .plainText)
        check("/p/run", line + "\necho hi\n", .plainText)
    }
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: /p/run with CR LF line ends is Shell Script, and with a leading blank line is Plain Text")
func interpreterLineEndExample() {
    check("/p/run", "#!/bin/sh\r\necho hi\r\n", shell)
    check("/p/run", "\n#!/bin/sh\n", .plainText)
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: with an env python3 first line, run.txt and run.prod are Plain Text, run.sh Shell Script, Makefile Makefile, no file Markdown, .run Python")
func interpreterSameTextDifferentNames() {
    let text = "#!/usr/bin/env python3\n"
    check("/p/run.txt", text, .plainText)
    check("/p/run.prod", text, .plainText)
    check("/p/run.sh", text, shell)
    check("/p/Makefile", text, DocumentFormat(name: "Makefile", syntaxLanguage: "shell", kind: .text))
    let untitled = Unit.format(for: nil, text: text)
    #expect(untitled == .markdown, "clause 4.7: no file expected Markdown, got \(untitled)")
    check("/p/.run", text, python)
}

// MARK: - 4.7 Must not

// clear-clause: document-files#4.7
@Test("document-files#4.7: the text never changes an untitled document, a name with an extension or a name in the by-name table")
func interpreterTextDoesNotChangeNamedFormats() {
    let texts = ["#!/usr/bin/env python3\n", "#!/bin/sh\n", "#!/usr/bin/env node\n", "#!/usr/bin/swift", "#!/usr/bin/ruby\n", "#!/usr/bin/env fish\n", "#!/usr/bin/perl\n", "# Title\n", "<html></html>", ""]
    for text in texts {
        let untitled = Unit.format(for: nil, text: text)
        #expect(untitled == .markdown, "clause 4.7: an untitled document with \(text.debugDescription) expected Markdown, got \(untitled)")
    }
    var names = FormatOracle.allNames + FormatOracle.allNames.map { $0.uppercased() }
    names += FormatOracle.allExtensions.map { "run." + $0 } + ["run.PROD", "run.txt", "run.x", "a.tar.gz", "run.1", "run.3.12"]
    for name in names {
        let expected = FormatOracle.format(forFileName: name)
        for text in texts { check("/p/" + name, text, expected) }
    }
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: only the first line counts: nothing on a later line names an interpreter")
func interpreterLooksOnlyAtFirstLine() {
    let later = [
        "\n#!/bin/sh\n", "echo hi\n#!/usr/bin/env python3\n", "# comment\n#!/usr/bin/env python3\nimport os\n", "\r#!/bin/sh", "\r\n#!/bin/sh\r\n",
        "\n\n\n#!/usr/bin/env node\n", "x\n#!/bin/zsh -f\n", "# -*- coding: utf-8 -*-\n#!/usr/bin/env python3\n",
        "#!/usr/bin/env\npython3\n", "#!/usr/bin/env\r\npython3\n", "#!\n/bin/sh\n", "#!\r\n/bin/sh\r\n", "#!/usr/bin/env -S\npython3\n", "#!/usr/bin/env FOO=bar\nnode\n",
    ]
    for text in later { check("/p/run", text, .plainText) }
    // The first line decides, whatever follows it.
    check("/p/run", "#!/bin/sh\n#!/usr/bin/env python3\n", shell)
    check("/p/run", "#!/usr/bin/env python3\n#!/bin/sh\n", python)
    check("/p/run", "#!/usr/bin/perl\n#!/bin/sh\n", .plainText)
    check("/p/run", "#!/bin/sh\n" + String(repeating: "#!/usr/bin/env python3\n", count: 50), shell)
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: the text never gives a rendered pane")
func interpreterNoRenderedPane() {
    let texts = [
        "<!DOCTYPE html>\n<html><body></body></html>\n", "<html>", "# Title\n\nSome *Markdown*.\n", "---\ntitle: x\n---\n", "#!/bin/sh\n# Title\n", "#!/usr/bin/env python3\n",
        "<?xml version=\"1.0\"?>\n<svg/>\n", "#!/usr/bin/env node\n<html>", "", "[link](http://x)\n",
    ]
    for text in texts {
        for path in ["/p/run", "/p/.run", "/p/README", "/p/run.txt", "/p/run.prod", "/p/Makefile", "/p/run."] {
            let actual = format(path, text)
            #expect(actual.kind == .text && !actual.hasRenderedPane, "clause 4.7: \(path) with \(text.debugDescription) expected kind text with no rendered pane, got \(actual)")
        }
    }
}

// MARK: - 4.7 The interpreter table, row by row

// clear-clause: document-files#4.7
@Test("document-files#4.7: table row python is Python (python)")
func interpreterRowPython() { checkRow(["python"], python) }

// clear-clause: document-files#4.7
@Test("document-files#4.7: table row sh bash zsh dash ksh is Shell Script (shell)")
func interpreterRowShell() { checkRow(["sh", "bash", "zsh", "dash", "ksh"], shell) }

// clear-clause: document-files#4.7
@Test("document-files#4.7: table row fish is Fish Script (shell), and not Shell Script")
func interpreterRowFish() {
    checkRow(["fish"], fish)
    #expect(format("/p/run", "#!/usr/bin/fish\n") != shell, "clause 4.7: fish expected Fish Script, got \(format("/p/run", "#!/usr/bin/fish\n"))")
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: table row node is JavaScript (javascript)")
func interpreterRowNode() { checkRow(["node"], javascript) }

// clear-clause: document-files#4.7
@Test("document-files#4.7: table row ruby is Ruby (ruby)")
func interpreterRowRuby() { checkRow(["ruby"], ruby) }

// clear-clause: document-files#4.7
@Test("document-files#4.7: table row swift is Swift (swift)")
func interpreterRowSwift() { checkRow(["swift"], swift) }

// clear-clause: document-files#4.7
@Test("document-files#4.7: an interpreter that isn't in the table is Plain Text, and an interpreter must match whole, with its case")
func interpreterNotInTable() {
    let names = [
        "perl", "php", "lua", "awk", "sed", "pwsh", "deno", "bun", "osascript", "Rscript", "tcsh", "csh", "ash", "rbash", "nodejs", "python-config", "pypy3", "pythonw", "swiftc", "swift-build",
        "bashx", "xsh", "fishy", "zshrc", "rubyx", "node_modules", "make", "env", "Python", "PYTHON", "Sh", "SH", "BASH", "Bash", "Zsh", "Node", "Ruby", "Swift", "Fish", "KSH", "Dash",
    ]
    for name in names {
        for line in ["#!/usr/bin/\(name)", "#!\(name)", "#!/usr/bin/env \(name)", "#!/bin/\(name) -x"] {
            check("/p/run", line + "\n", .plainText)
        }
    }
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: the interpreter is matched with its case, `env` too")
func interpreterMatchedWithCase() {
    for line in ["#!/bin/BASH", "#!/bin/Sh", "#!/usr/bin/env Python3", "#!/usr/bin/env PYTHON", "#!/usr/bin/ENV python3", "#!/usr/bin/Env python3", "#!/usr/bin/env NODE", "#!/usr/bin/RUBY", "#!/usr/bin/Swift", "#!/usr/bin/FISH"] {
        check("/p/run", line, .plainText)
        check("/p/run", line + "\n", .plainText)
    }
    check("/p/run", "#!/bin/bash", shell)
    check("/p/run", "#!/usr/bin/env python3", python)
}

// MARK: - 4.7 The `#!` and the words

// clear-clause: document-files#4.7
@Test("document-files#4.7: a first line names an interpreter only when its first two characters are #!")
func interpreterNeedsShebang() {
    let notShebangs = [
        " #!/bin/sh", "\t#!/bin/sh", "#/bin/sh", "!#/bin/sh", "# !/bin/sh", "#\t!/bin/sh", "//!/bin/sh", "'#!/bin/sh", "\u{FEFF}#!/bin/sh", "# /usr/bin/env python3", "/bin/sh", "sh", "python3",
        "env python3", "#", "#!", "#! ", "#!\t", "#!   ", "!", "x#!/bin/sh", "echo '#!/bin/sh'",
    ]
    for line in notShebangs {
        check("/p/run", line, .plainText)
        check("/p/run", line + "\necho hi\n", .plainText)
    }
    check("/p/run", "#!/bin/sh", shell)
    check("/p/run", "#!sh", shell)
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: words are parted by spaces and tabs, as many as there are")
func interpreterWordsPartedBySpacesAndTabs() {
    for line in ["#!\t/bin/sh", "#!  \t /bin/bash -e", "#!/bin/sh\t", "#!/bin/sh   ", "#!\t \tsh", "#!   /bin/zsh\t-f   -x", "#! \t/usr/bin/sh\t"] {
        check("/p/run", line, shell)
    }
    for line in ["#!/usr/bin/env\tpython3", "#!/usr/bin/env \t -S\tLANG=C\t\tpython3", "#!\t/usr/bin/env\t\t-S\t python3.12"] {
        check("/p/run", line, python)
    }
    check("/p/run", "#!/bin/sh python", shell)
    check("/p/run", "#!/bin/sh\tpython", shell)
    check("/p/run", "#!/bin/sh   perl\tpython", shell)
    check("/p/run", "#!/usr/bin/perl sh", .plainText)
    check("/p/run", "#! \t/usr/bin/perl\tpython", .plainText)
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: other white space neither parts words nor ends the first line")
func interpreterOtherWhiteSpace() {
    // The clause names spaces and tabs for words, and the line feed and carriage return for the line's end.
    for separator in ["\u{A0}", "\u{2003}", "\u{3000}", "\u{2028}", "\u{2029}", "\u{85}", "\u{0B}", "\u{0C}"] {
        check("/p/run", "#!/bin/sh\(separator)echo", .plainText)
        check("/p/run", "#!/bin/sh\(separator)\necho", .plainText)
        check("/p/run", "#!/usr/bin/env python3\(separator)-u", .plainText)
        check("/p/run", "#!/usr/bin/env\(separator)python3", .plainText)
        // After a space, the separator is only part of a later word: the first word still decides.
        check("/p/run", "#!/bin/sh \(separator)x", shell)
    }
}

// MARK: - 4.7 env

// clear-clause: document-files#4.7
@Test("document-files#4.7: env names the first word after it that neither starts with - nor holds =")
func interpreterEnvForms() {
    let forms: [(String, DocumentFormat)] = [
        ("#!/usr/bin/env python3", python), ("#!/bin/env python", python), ("#!env python", python), ("#!/usr/local/bin/env python3", python), ("#! /usr/bin/env python3", python),
        ("#!/usr/bin/env -S python3 -u", python), ("#!/usr/bin/env -i python3", python), ("#!/usr/bin/env FOO=bar python3", python),
        ("#!/usr/bin/env -S LANG=C python3.12 -u", python), ("#!/usr/bin/env A=1 B=2 -x node", javascript), ("#!/usr/bin/env /usr/local/bin/python3", python),
        ("#!/usr/bin/env python=3 node", javascript), ("#!/usr/bin/env -python3 sh", shell), ("#!/usr/bin/env A=/usr/bin/x ruby", ruby), ("#! /usr/bin/env  -S  swift", swift),
        ("#!/usr/bin/env - fish", fish), ("#!/usr/bin/env A=b=c -- bash", shell), ("#!/usr/bin/env x= zsh", shell), ("#!/usr/bin/env -S -i FOO=1 ksh -e", shell),
        ("#!/usr/bin/env python3 perl", python), ("#!/usr/bin/env sh python", shell),
    ]
    for (line, expected) in forms {
        check("/p/run", line, expected)
        check("/p/run", line + "\n", expected)
        check("/p/run", line + "\r\nrest\r\n", expected)
    }
    // Only the first word's last path component being `env` makes the next word the interpreter.
    check("/p/run", "#!/bin/sh env python3", shell)
    check("/p/run", "#!/bin/sh -c env python3", shell)
    check("/p/run", "#!/bin/zsh -f env node", shell)
    check("/p/run", "#!/usr/bin/perl env python3", .plainText)
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: an env line that names no interpreter on its first line is Plain Text")
func interpreterEnvNamesNothing() {
    let lines = [
        "#!/usr/bin/env", "#!/usr/bin/env ", "#!/usr/bin/env\t", "#!env", "#!/usr/bin/env -S", "#!/usr/bin/env FOO=bar", "#!/usr/bin/env -i A=b -u", "#!/usr/bin/env -S LANG=C",
        "#!/usr/bin/env perl", "#!/usr/bin/env -S perl", "#!/usr/bin/env FOO=bar perl", "#!/usr/bin/env env python3", "#!/usr/bin/env env", "#!/usr/bin/envx python3", "#!/usr/bin/env\npython3",
        "#!/usr/bin/env\r\npython3", "#!/usr/bin/env\rpython3", "#!/usr/bin/env -S\n python3", "#!/usr/bin/env PYTHON3", "#!/usr/bin/env python3x",
    ]
    for line in lines {
        check("/p/run", line, .plainText)
        check("/p/run", line + "\n", .plainText)
    }
}

// MARK: - 4.7 Trailing digits and dots

// clear-clause: document-files#4.7
@Test("document-files#4.7: digits and dots at the end of the interpreter are left out")
func interpreterTrailingDigitsAndDots() {
    let stripped: [(String, DocumentFormat)] = [
        ("python3", python), ("python3.12", python), ("python2.7.1", python), ("python.3", python), ("python..", python), ("python3.", python), ("python0123456789", python), ("python3.12.1", python),
        ("sh5", shell), ("bash5.2", shell), ("zsh5.9", shell), ("ksh93", shell), ("dash0", shell), ("sh.", shell), ("fish3", fish), ("node18", javascript), ("node20.11.1", javascript),
        ("ruby3.2", ruby), ("ruby3", ruby), ("swift5", swift), ("swift6.2", swift), ("swift.", swift),
    ]
    for (name, expected) in stripped {
        for line in ["#!/usr/bin/\(name)", "#!\(name)", "#!/usr/bin/env \(name)", "#!/opt/python3.12/bin/\(name)", "#!/usr/bin/env -S \(name) -u"] {
            check("/p/run", line, expected)
            check("/p/run", line + "\n", expected)
        }
    }
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: digits, dots and other characters before or inside the interpreter's name are kept")
func interpreterKeepsOtherDigitsAndDots() {
    let kept = [
        "python3a", "python3x", "python3.x", "python-3", "python_3", "py3", "p3ython", "2sh", "3.12", "3", ".", "sh.exe", "python3.12.exe", "bash5-x", "node-18", "ruby3-rc1", "sh.d", "zsh5.9b", "s5h", "n0de",
    ]
    for name in kept {
        for line in ["#!/usr/bin/\(name)", "#!\(name)", "#!/usr/bin/env \(name)"] {
            check("/p/run", line, .plainText)
        }
    }
    // Digits and dots in the folders on the way don't count, only the last path component.
    check("/p/run", "#!/opt/python3.12/bin/python", python)
    check("/p/run", "#!/usr/bin3/sh", shell)
    check("/p/run", "#!/opt/ruby3.2/bin/node18", javascript)
    check("/p/run", "#!/opt/sh/bin/perl", .plainText)
    check("/p/run", "#!/opt/python/bin/perl5", .plainText)
}

// MARK: - 4.7 Line ends

// clear-clause: document-files#4.7
@Test("document-files#4.7: the first line ends at the first line feed or carriage return")
func interpreterLineEnds() {
    for text in [
        "#!/bin/sh", "#!/bin/sh\n", "#!/bin/sh\r", "#!/bin/sh\r\n", "#!/bin/sh\necho hi", "#!/bin/sh\recho hi", "#!/bin/sh\r\necho hi\r\n", "#!/bin/sh\n\n\n", "#!/bin/sh  \t\n", "#!/bin/sh\r\r\n",
        "#!/bin/sh\n\r", "#!/bin/sh\r\r", "#!/bin/sh\n#!/usr/bin/env python3",
    ] {
        check("/p/run", text, shell)
    }
    for text in ["#!/usr/bin/env python3\r\n", "#!/usr/bin/env python3\r", "#!/usr/bin/env -S python3\r\nimport os\r\n", "#!python3\rimport os"] {
        check("/p/run", text, python)
    }
    for text in ["\n#!/bin/sh\n", "\r#!/bin/sh", "\r\n#!/bin/sh\r\n", "\n\n#!/bin/sh", "\r\r#!/bin/sh", "\n\r#!/bin/sh"] {
        check("/p/run", text, .plainText)
    }
}

// MARK: - 4.7 Names with no extension

// clear-clause: document-files#4.7
@Test("document-files#4.7: a name with no extension takes its format from the text, wherever the file is")
func interpreterNoExtensionNames() {
    let paths = [
        "/p/run", "/p/clear", "/p/.run", "/p/.hidden", "/p/..run", "/p/run.", "/p/a.b.", "/p/x..", "/p/zshrc", "/p/xmakefile", "/p/Makefile2", "/p/dockerfile2", "/p/my script", "/p/a.b/run",
        "/p/archive.tar.gz/run", "/Users/sam/Dev.sh/run", "/p/run.d/tool", "/p/.md/run", "/run", "/p/Package", "/p/Package.swiftx/run", "/p/.git/hooks/pre-commit",
    ]
    for path in paths {
        check(path, "#!/usr/bin/env python3\nimport os\n", python)
        check(path, "#!/bin/sh\n", shell)
        check(path, "plain text\n", .plainText)
        check(path, "", .plainText)
    }
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: a name with an extension, known or not, or in the by-name table, ignores the text")
func interpreterExtensionAndNameWin() {
    let python3 = "#!/usr/bin/env python3\n"
    check("/p/run.sh", python3, shell)
    check("/p/run.txt", "#!/bin/sh\n", .plainText)
    check("/p/run.prod", "#!/bin/sh\n", .plainText)
    check("/p/run.PY", "#!/bin/sh\n", python)
    check("/p/run.rb", "#!/usr/bin/env node\n", ruby)
    check("/p/run.js", python3, javascript)
    check("/p/run.swift", python3, swift)
    check("/p/a.md", python3, .markdown)
    check("/p/a.html", python3, .html)
    check("/p/a.json", python3, DocumentFormat(name: "JSON", syntaxLanguage: "json", kind: .text))
    check("/p/a.gz", python3, .plainText)
    check("/p/archive.tar.gz", python3, .plainText)
    check("/p/.zshrc", python3, shell)
    check("/p/.ENV", python3, shell)
    check("/p/prod.env", "#!/bin/sh\n", DocumentFormat(name: "Environment", syntaxLanguage: "shell", kind: .text))
    check("/p/Makefile", python3, DocumentFormat(name: "Makefile", syntaxLanguage: "shell", kind: .text))
    check("/p/MAKEFILE", python3, DocumentFormat(name: "Makefile", syntaxLanguage: "shell", kind: .text))
    check("/p/Dockerfile", "#!/bin/sh\n", DocumentFormat(name: "Dockerfile", syntaxLanguage: "shell", kind: .text))
    check("/p/Gemfile", python3, ruby)
    check("/p/package.swift", python3, swift)
    check("/p/.gitignore", python3, DocumentFormat(name: "Config", syntaxLanguage: nil, kind: .text))
    // The by-name table is for the whole name only: a name that merely ends with one has an extension, or none.
    check("/p/my.zshrc", python3, .plainText)
    check("/p/Makefile.bak", python3, .plainText)
}

// MARK: - 4.7 Boundaries

// clear-clause: document-files#4.7
@Test("document-files#4.7: the shortest and the longest first lines")
func interpreterBoundaries() {
    for text in ["", "#", "!", "#!", "#!/", "#!/ ", "#! /", "#!-", "#!=", "#!.", "#!3", "#!/bin/", "#!\n", "#!\n#!/bin/sh"] {
        check("/p/run", text, .plainText)
    }
    check("/p/run", "#!sh", shell)
    check("/p/run", "#!sh\n", shell)
    check("/p/run", "#!/sh", shell)
    check("/p/run", "#!node", javascript)
    check("/p/run", "#!" + String(repeating: " ", count: 100_000) + "/bin/sh", shell)
    check("/p/run", "#!" + String(repeating: "\t ", count: 50_000) + "python3\n", python)
    check("/p/run", "#!/bin/sh " + String(repeating: "x", count: 200_000), shell)
    check("/p/run", "#!/bin/sh\n" + String(repeating: "x", count: 2_000_000), shell)
    check("/p/run", "#!/usr/bin/env python3 " + String(repeating: "a", count: 2_000_000), python)
    check("/p/run", "#!" + String(repeating: "x", count: 200_000), .plainText)
    check("/p/run", "#!/usr/bin/env " + String(repeating: "-", count: 200_000), .plainText)
    check("/p/run", String(repeating: "x", count: 2_000_000) + "\n#!/bin/sh", .plainText)
    check("/p/run", String(repeating: "\n", count: 100_000) + "#!/bin/sh", .plainText)
    check("/p/run", "#!/usr/bin/env " + String(repeating: "A=b ", count: 50_000) + "node", javascript)
}

// MARK: - 4.7 with the document's own text

// clear-clause: document-files#4.7, document-files#1.5, document-files#1.1
@Test("document-files#4.7: the text a file opens with decides, the byte order mark and the line ends as 1.1 and 1.5 give them")
func interpreterFromDecodedBytes() throws {
    let withMark = try Unit.decodeFile(Data([0xEF, 0xBB, 0xBF] + utf8Bytes("#!/bin/sh\necho hi\n")))
    #expect(withMark.hasByteOrderMark, "clause 1.5: expected the mark to be remembered")
    check("/p/run", withMark.text, shell)
    let crlf = try Unit.decodeFile(Data(utf8Bytes("#!/usr/bin/env python3\r\nimport os\r\n")))
    check("/p/run", crlf.text, python)
    let doubleMark = try Unit.decodeFile(Data([0xEF, 0xBB, 0xBF, 0xEF, 0xBB, 0xBF] + utf8Bytes("#!/bin/sh\n")))
    #expect(doubleMark.text.unicodeScalars.first?.value == 0xFEFF, "clause 1.5: the second mark is a character of the text")
    check("/p/run", doubleMark.text, .plainText)
    let plain = try Unit.decodeFile(Data(utf8Bytes("Read me\n")))
    check("/p/README", plain.text, .plainText)
}

// MARK: - 4.7 Property and fuzz

private func randomName(_ rng: inout SplitMix64) -> String? {
    let letters = Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 _-")
    func base() -> String { "x" + String((0 ..< Int.random(in: 1 ... 8, using: &rng)).map { _ in letters.randomElement(using: &rng)! }) }
    let bare = ["run", "clear", "script", "README", "zshrc", "bootstrap", "build-tool", "Makefile2", "xmakefile", "dockerfile2", "my script", "a", "tool_1"]
    let hidden = [".run", ".hidden", ".tool", "..run", "run.", "x..", "a.b."]
    let junkExtensions = ["rtf", "doc", "pdf", "gz", "bak", "lock", "mdx", "php", "jsonl", "m4", "tex", "r", "pl", "lua", "prod", ""]
    switch Int.random(in: 0 ..< 12, using: &rng) {
    case 0, 1, 2, 3: return bare.randomElement(using: &rng)!
    case 4: return hidden.randomElement(using: &rng)!
    case 5: return ShebangGenerator.randomCase(FormatOracle.allNames.randomElement(using: &rng)!, &rng)
    case 6: return base() + "." + ShebangGenerator.randomCase(FormatOracle.allExtensions.randomElement(using: &rng)!, &rng)
    case 7: return base() + "." + junkExtensions.randomElement(using: &rng)!
    case 8: return FormatOracle.allNames.randomElement(using: &rng)! + [".bak", "x", ".swift", ".md"].randomElement(using: &rng)!
    case 9: return base()
    case 10: return nil
    default: return bare.randomElement(using: &rng)!
    }
}

// clear-clause: document-files#4.7, document-files#4.2, document-files#4.4, document-files#4.5
@Test("document-files#4.7: property: format(for:text:) agrees with the reference for 1,500 generated names and texts")
func interpreterProperty() {
    var rng = AuditSeed.generator(salt: 48)
    var hits: [String: Int] = [:]
    for iteration in 0 ..< 1500 {
        let name = randomName(&rng)
        let text = iteration % 5 == 4 ? ShebangGenerator.randomText(&rng, maxCount: 60) : ShebangGenerator.text(&rng)
        let directory = ["/p/", "/Users/sam/Notes/", "/a.b/", "/"].randomElement(using: &rng)!
        let actual: DocumentFormat
        let expected: DocumentFormat
        if let name {
            actual = Unit.format(for: fileURL(directory + name), text: text)
            expected = FormatOracle.format(forFileName: name, text: text)
        } else {
            actual = Unit.format(for: nil, text: text)
            expected = .markdown
        }
        if let name, (name as NSString).pathExtension.isEmpty, !FormatOracle.allNames.contains(name.lowercased()) { hits[expected.name, default: 0] += 1 }
        if name == nil { hits["untitled", default: 0] += 1 }
        #expect(actual == expected, "clauses 4.7/4.2: iteration \(iteration): \(name.map { directory + $0 } ?? "(untitled)") with \(text.debugDescription): expected \(expected), got \(actual). \(AuditSeed.note)")
    }
    // The generator must reach every outcome, or the property proves little.
    for expected in InterpreterOracle.allFormats + [.plainText] {
        #expect((hits[expected.name] ?? 0) > 0, "clause 4.7: the generator never produced \(expected.name) from a text (hits \(hits)). \(AuditSeed.note)")
    }
    #expect((hits["untitled"] ?? 0) > 0, "clause 4.2: the generator never produced an untitled document (hits \(hits)). \(AuditSeed.note)")
}

private func fuzzText(_ rng: inout SplitMix64, _ iteration: Int) -> String {
    let special: [Unicode.Scalar] = [" ", "\t", "\n", "\r", "#", "!", "/", "-", "=", ".", "0", "\u{0}", "\u{FEFF}", "\u{2028}", "\u{85}", "\u{E9}", "\u{1F389}", "\u{301}", "\u{200D}"]
    func scalars(_ text: String) -> [Unicode.Scalar] { Array(text.unicodeScalars) }
    func text(_ scalars: [Unicode.Scalar]) -> String {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        return String(view)
    }
    switch iteration % 6 {
    case 0:
        return text((0 ..< Int.random(in: 0 ... 200, using: &rng)).map { _ in Unicode.Scalar(UInt32.random(in: 0 ... 0x10FFFF, using: &rng)) ?? "\u{FFFD}" })
    case 1:
        var result = scalars(ShebangGenerator.text(&rng))
        for _ in 0 ..< Int.random(in: 1 ... 4, using: &rng) {
            let position = result.isEmpty ? 0 : Int.random(in: 0 ..< result.count, using: &rng)
            switch Int.random(in: 0 ..< 3, using: &rng) {
            case 0: if !result.isEmpty { result.remove(at: position) }
            case 1: result.insert(special.randomElement(using: &rng)!, at: min(position, result.count))
            default: if !result.isEmpty { result[position] = special.randomElement(using: &rng)! }
            }
        }
        return text(result)
    case 2: return ShebangGenerator.text(&rng)
    case 3:
        var result = scalars(TextGenerator.string(&rng, maxCount: 300))
        for _ in 0 ..< 3 { result.insert(special.randomElement(using: &rng)!, at: Int.random(in: 0 ... result.count, using: &rng)) }
        return text(result)
    case 4: return "#!" + String(repeating: [" ", "/bin/sh ", "env ", "-S ", "A=b ", "\t"].randomElement(using: &rng)!, count: Int.random(in: 1 ... 20_000, using: &rng)) + "python3"
    default: return text((0 ..< Int.random(in: 0 ... 120, using: &rng)).map { _ in Unicode.Scalar(UInt8.random(in: 0 ... 0x7F, using: &rng)) })
    }
}

// clear-clause: document-files#4.7, document-files#4.2, document-files#4.3
@Test("document-files#4.7: fuzz: arbitrary text and names never crash and never break a clause")
func interpreterFuzz() {
    var rng = AuditSeed.generator(salt: 49)
    let allowed = Set(InterpreterOracle.allFormats + [.plainText, .markdown, .html] + FormatOracle.extensionRows.map { DocumentFormat(name: $0.name, syntaxLanguage: $0.syntax, kind: FormatOracle.kind(forExtension: $0.keys[0])) } + FormatOracle.nameRows.map { DocumentFormat(name: $0.name, syntaxLanguage: $0.syntax, kind: .text) })
    let pool = Array("abcXYZ019 ._-=é🎉#!").map(String.init)
    for iteration in 0 ..< 3000 {
        let text = fuzzText(&rng, iteration)
        let nilCase = iteration % 17 == 0
        let name = (0 ..< Int.random(in: 1 ... 12, using: &rng)).map { _ in pool.randomElement(using: &rng)! }.joined()
        let url: URL? = nilCase ? nil : fileURL("/p/" + name)
        let actual = Unit.format(for: url, text: text)
        let again = Unit.format(for: url, text: text)
        func detail() -> String { "iteration \(iteration): \(url?.path ?? "(untitled)") with \(String(text.debugDescription.prefix(120))): got \(actual). \(AuditSeed.note)" }
        #expect(actual == again, "clause 4.7: the same name and text gave two formats: \(detail())")
        #expect(allowed.contains(actual), "clause 4.7: a format the clauses can't produce: \(detail())")
        #expect(actual.hasRenderedPane == (actual.kind != .text), "clause 4.3: rendered pane must follow the kind: \(detail())")
        if nilCase {
            #expect(actual == .markdown, "clause 4.2: an untitled document expected Markdown: \(detail())")
            continue
        }
        let nameOnly = FormatOracle.format(forFileName: name)
        let hasExtension = !(name as NSString).pathExtension.isEmpty
        if hasExtension || FormatOracle.allNames.contains(name.lowercased()) {
            #expect(actual == nameOnly, "clause 4.7: the text must not change a name with an extension or in the by-name table, expected \(nameOnly): \(detail())")
        } else {
            #expect(actual == .plainText || InterpreterOracle.allFormats.contains(actual), "clause 4.7: a name with no extension is Plain Text or an interpreter's format: \(detail())")
            let expected = FormatOracle.format(forFileName: name, text: text)
            #expect(actual == expected, "clause 4.7: the text is read as Unicode scalars, expected \(expected): \(detail())")
            #expect(!actual.hasRenderedPane, "clause 4.7: the text must not give a rendered pane: \(detail())")
        }
    }
    // A few very large texts, which come from outside too.
    for text in [String(repeating: "#!/bin/sh\n", count: 200_000), String(repeating: "\u{1F389}", count: 500_000), String(repeating: "\r\n", count: 500_000) + "#!/bin/sh"] {
        let actual = Unit.format(for: fileURL("/p/run"), text: text)
        #expect(allowed.contains(actual), "clause 4.7: a large text gave \(actual). \(AuditSeed.note)")
    }
}
