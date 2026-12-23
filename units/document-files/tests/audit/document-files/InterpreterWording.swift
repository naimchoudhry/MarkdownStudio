import Testing
import Foundation
import DocumentFilesContract
import DocumentFiles

// 4.7 reads the text as Unicode scalars, takes the digits as 0 to 9, a word's last path component as what follows
// its last "/", and `env` as that exact name. These tests hold those readings, and the two Examples that say so.

private func format(_ path: String, _ text: String) -> DocumentFormat { Unit.format(for: fileURL(path), text: text) }

private let python = DocumentFormat(name: "Python", syntaxLanguage: "python", kind: .text)
private let shell = DocumentFormat(name: "Shell Script", syntaxLanguage: "shell", kind: .text)
private let javascript = DocumentFormat(name: "JavaScript", syntaxLanguage: "javascript", kind: .text)

private func check(_ text: String, _ expected: DocumentFormat, path: String = "/p/run") {
    let actual = format(path, text)
    #expect(actual == expected, "clause 4.7: \(path) with \(String(text.debugDescription.prefix(200))): expected \(expected), got \(actual)")
    #expect(!actual.hasRenderedPane, "clause 4.7: \(path) with \(String(text.debugDescription.prefix(200))): no rendered pane expected, got \(actual)")
}

// MARK: - The two new Examples

// clear-clause: document-files#4.7
@Test("document-files#4.7: /p/run with #!/bin/sh/ (nothing follows the last /) and #!/usr/bin/env2 python (not env) is Plain Text")
func interpreterSlashAndEnv2Examples() {
    for text in ["#!/bin/sh/", "#!/usr/bin/env2 python"] {
        check(text, .plainText)
        check(text + "\n", .plainText)
        check(text + "\r\necho hi\r\n", .plainText)
    }
}

// MARK: - Unicode scalars

// clear-clause: document-files#4.7
@Test("document-files#4.7: the first two scalars must be #!, so a mark after the # is not a shebang and a mark after the ! is part of the first word")
func interpreterFirstTwoScalars() {
    for text in ["#\u{301}!/bin/sh", "#\u{200D}!/bin/sh", "#\u{FE0F}!/bin/sh", "\u{301}#!/bin/sh", " \u{301}#!/bin/sh", "#\u{308}!/usr/bin/env python3", "#!\u{301}sh", "#!\u{200D}sh", "#!\u{301}python3", "#!\u{301}"] {
        check(text, .plainText)
        check(text + "\necho hi\n", .plainText)
    }
    // After the two scalars, a mark opens the first word; its last path component is what follows the last "/".
    check("#!\u{301}/bin/sh", shell)
    check("#!\u{FE0F}/bin/sh\n", shell)
    check("#!\u{200D}/usr/bin/env python3", python)
    check("#!\u{301}/usr/bin/env\u{301} python3", .plainText)
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: words are parted by the space and tab scalars, and a mark after one is a word of its own or the start of the next word")
func interpreterMarksAmongWords() {
    check("#!/bin/sh \u{301}x", shell)
    check("#!/bin/sh\t\u{200D}", shell)
    check("#! \u{301}/bin/sh", shell)
    check("#! \u{301}sh", .plainText)
    check("#! \u{301} /bin/sh", .plainText)
    check("#!\t\u{301}\t/bin/sh", .plainText)
    check("#!/bin/sh\u{301} -x", .plainText)
    check("#!/bin/\u{301}sh", .plainText)
    check("#!/bin/sh\u{FE0F}", .plainText)
    check("#!/usr/bin/env \u{301} python3", .plainText)
    check("#!/usr/bin/env \u{301}\tpython3", .plainText)
    check("#!/usr/bin/env \u{301}python3", .plainText)
    check("#!/usr/bin/env -S\u{301} python3", python)
    check("#!/usr/bin/env A\u{301}=b python3", python)
    check("#!/usr/bin/env \u{301}= python3", python)
    check("#!/usr/bin/env \u{301}-S python3", .plainText)
    check("#!/usr/bin/env \u{200D}-S\tpython3", .plainText)
    check("#!/usr/bin/env\u{301} python3", .plainText)
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: the first line ends at the first line feed or carriage return scalar, whatever mark follows it or comes before it")
func interpreterMarksAtLineEnds() {
    for text in ["#!/bin/sh\r\u{301}x", "#!/bin/sh\n\u{301}", "#!/bin/sh\r\n\u{301}", "#!/bin/sh\n\u{200D}\u{FE0F}", "#!/usr/bin/env python3\r\u{301}", "#!/bin/sh\r\u{301}\n"] {
        check(text, text.hasPrefix("#!/usr/bin/env python3") ? python : shell)
    }
    for text in ["#!/usr/bin/env\r\u{301}python3", "#!/usr/bin/env\n\u{301}python3", "\r\u{301}#!/bin/sh", "\n\u{301}#!/bin/sh", "\u{301}\n#!/bin/sh", "#!/bin/sh\u{301}\n", "#!/bin/sh\u{301}\r\n", "#!\r\u{301}/bin/sh"] {
        check(text, .plainText)
    }
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: a mark put in at any scalar of a first line gives what the scalars give, and one put in after the first line changes nothing")
func interpreterMarkAtEveryPosition() {
    let lines = [
        "#!/bin/sh -e", "#!/usr/bin/env python3", "#!/usr/bin/env -S LANG=C node", "#!python3.12", "#! \t/bin/zsh", "#!/usr/bin/env", "#!/bin/sh/", "#!/usr/bin/env2 python",
        "x#!/bin/sh", "#!/usr/bin/env A=b ruby3", "#!\t/opt/homebrew/bin/fish\t-l",
    ]
    for line in lines {
        let scalars = Array(line.unicodeScalars)
        let plain = format("/p/run", line + "\nrest\n")
        for mark in ShebangGenerator.marks {
            for index in 0 ... scalars.count {
                var view = String.UnicodeScalarView()
                view.append(contentsOf: scalars[0 ..< index])
                view.append(contentsOf: mark.unicodeScalars)
                view.append(contentsOf: scalars[index...])
                let text = String(view) + "\nrest\n"
                let expected = InterpreterOracle.format(forText: text) ?? DocumentFormat.plainText
                let actual = format("/p/run", text)
                #expect(actual == expected, "clause 4.7: \(text.debugDescription): expected \(expected), got \(actual)")
            }
            let after = format("/p/run", line + "\n" + mark + "rest\n")
            #expect(after == plain, "clause 4.7: a mark after the first line changed \(line.debugDescription): expected \(plain), got \(after)")
        }
    }
}

// MARK: - Digits

// clear-clause: document-files#4.7
@Test("document-files#4.7: the digits left out at the end of the interpreter are 0 to 9, and the dots; no other digit or dot")
func interpreterDigitsAreZeroToNine() {
    // Left out: every digit 0 to 9, and dots, in any mix.
    for tail in ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "09", "90", "0123456789", ".", "..", "3.9.", ".0.", "9.9.9"] {
        check("#!/usr/bin/python" + tail, python)
        check("#!/usr/bin/env node" + tail + "\n", javascript)
        check("#!/bin/sh" + tail, shell)
    }
    // Kept: digits and dots of other scripts and kinds.
    let others = [
        "\u{663}", "\u{FF13}", "\u{B2}", "\u{B3}", "\u{2463}", "\u{FF0E}", "\u{3002}", "\u{2024}", "\u{966}", "\u{E53}", "\u{1D7D9}", "\u{663}\u{663}", "3\u{663}", "\u{663}3", "3.\u{FF0E}", "\u{FF13}.3", "\u{2155}",
    ]
    for tail in others {
        check("#!/usr/bin/python" + tail, .plainText)
        check("#!/usr/bin/env node" + tail + "\n", .plainText)
        check("#!/bin/sh" + tail, .plainText)
        check("#!/usr/bin/env -S ruby" + tail + " -x", .plainText)
    }
}

// MARK: - What follows the last /

// clear-clause: document-files#4.7
@Test("document-files#4.7: a word's last path component is what follows its last /, so nothing follows a trailing /")
func interpreterLastSlash() {
    for line in [
        "#!/bin/sh/", "#!/bin/sh//", "#!sh/", "#!python3/", "#!/usr/bin/", "#!/usr/bin//", "#!/", "#!//", "#!/bin/sh/ -x", "#!/usr/bin/python3/\n", "#! /usr/bin/env/", "#!/usr/bin/env python3/", "#!/usr/bin/env -S node/",
        "#!/usr/bin/env /usr/bin/", "#!/usr/bin/env /", "#!/usr/bin/env python/ sh", "#!/bin/env/ python", "#!env/ python", "#!/opt/sh/bin/",
    ] {
        check(line, .plainText)
        check(line + "\necho hi\n", .plainText)
    }
    // What follows the last "/" counts, however many "/" come before it.
    check("#!/bin//sh", shell)
    check("#!//sh", shell)
    check("#!/usr//local///bin/python3", python)
    check("#!/usr/bin/env //python3", python)
    check("#!/usr/bin//env python3", python)
    check("#!/opt/sh/bin/node", javascript)
    check("#!/opt/sh/python3.12", python)
    check("#!/a/b/c/d/e/f/g/h/sh -e", shell)
}

// MARK: - Exactly env

// clear-clause: document-files#4.7
@Test("document-files#4.7: only a last path component that is exactly env makes the next word the interpreter")
func interpreterExactlyEnv() {
    for line in [
        "#!/usr/bin/env2 python", "#!/usr/bin/env3 python3", "#!/usr/bin/env0 node", "#!/usr/bin/env. python", "#!/usr/bin/env.3 sh", "#!/usr/bin/env2. python", "#!/usr/bin/envx python", "#!/usr/bin/xenv python3",
        "#!/usr/bin/env_ python", "#!/usr/bin/env-S python", "#!/usr/bin/env/ python", "#!/usr/bin/ENV python", "#!/usr/bin/Env python", "#!env2 python", "#!env. node", "#!/bin/env9 -S python3", "#!/usr/bin/env\u{301} python",
        "#!/usr/bin/env2 -S LANG=C python3",
    ] {
        check(line, .plainText)
        check(line + "\n", .plainText)
    }
    check("#!/usr/bin/env python", python)
    check("#!/usr/bin//env python", python)
    check("#!/opt/env2/bin/env python", python)
    check("#!/opt/env/bin/sh python", shell)
    check("#!env python", python)
    // The word after env is itself read for its last path component and its digits, and is not read for env again.
    check("#!/usr/bin/env env2 python", .plainText)
    check("#!/usr/bin/env /usr/bin/env python", .plainText)
}

// clear-clause: document-files#4.7
@Test("document-files#4.7: after env, a word is skipped wherever its = stands: first, in the middle, last, or alone")
func interpreterEqualsSignAnywhere() {
    // Each of these words holds "=", so env skips it and the next word is the interpreter.
    let skipped = [
        "=", "==", "=x", "=python3", "=sh", "=/usr/bin/python3", "=-S", "=a=", "x=", "python3=", "python=", "A=b", "py=thon", "pyth=on3", "a==b", "A=/usr/bin/x", "/opt/a=b/python3", "/opt/=/sh", "/opt/x=", "=/",
    ]
    for word in skipped {
        check("#!/usr/bin/env \(word) python3", python)
        check("#!/usr/bin/env \(word)\tnode\n", javascript)
        check("#!/usr/bin/env -S \(word) \(word) python3 -u", python)
        check("#!/usr/bin/env \(word) -i \(word) sh", shell)
        // Skipped, and nothing after it to run.
        check("#!/usr/bin/env \(word)", .plainText)
        check("#!/usr/bin/env \(word) \(word)\n", .plainText)
        check("#!/usr/bin/env \(word)\npython3", .plainText)
    }
    // A word that names an interpreter but holds "=" is not the interpreter.
    for word in ["=python3", "python=3", "python3=", "=sh", "sh=", "s=h", "=node", "ruby=2", "=swift", "=fish"] {
        check("#!/usr/bin/env \(word)", .plainText)
    }
    // Without the "=", the same words are the interpreter.
    check("#!/usr/bin/env python3", python)
    check("#!/usr/bin/env sh", shell)
    // The word after #! is not skipped for its "=": only the words after env are.
    check("#!=sh", .plainText)
    check("#!/bin/=sh", .plainText)
    check("#!/bin/sh =x", shell)
    check("#!/bin/sh x=y", shell)
}
