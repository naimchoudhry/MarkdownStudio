import Foundation

/// Random first lines and texts for the format tests (document-files#4.7, #4.8): the interpreter lines the clause
/// describes in every form, near-misses of each, and ordinary text. The clause reads the text as Unicode scalars, so
/// combining marks may sit anywhere, next to `#!`, a separator or a line end, and a word may end in "/".
enum ShebangGenerator {
    static let interpreters = ["python", "sh", "bash", "zsh", "dash", "ksh", "fish", "node", "ruby", "swift"]
    static let others = ["perl", "php", "tcsh", "csh", "ash", "lua", "pwsh", "nodejs", "python-config", "pypy3", "awk", "env", "3.12", "Rscript", "osascript", "deno", "sh/", "python3/", "env/", "", "env2", "env.", "python\u{663}", "python\u{FF13}", "node\u{B2}"]
    static let directories = ["", "/bin/", "/usr/bin/", "/usr/local/bin/", "/opt/homebrew/bin/", "./", "../bin/", "/usr//bin/", "/opt/py3.9/bin/"]
    static let versions = ["", "", "", "3", "3.12", "2.7", ".1", "5", "93", "18.2.1", "."]
    static let spaces = [" ", " ", "  ", "\t", " \t "]
    static let terminators = ["", "\n", "\n", "\r", "\r\n", "\n\n"]
    static let envOptions = ["-S", "-i", "-u", "-", "-python3", "LANG=C", "A=b", "x=", "python=3", "A=/usr/bin/x", "A=b=c", "=x", "=", "==", "=python3", "=/bin/sh", "=-S", "/opt/a=b/node", "py=thon", "python3="]
    static let marks = ["\u{301}", "\u{308}", "\u{200D}", "\u{FE0F}", "\u{20E3}"]
    static let notShebangs = [
        "", "#", "#!", "#! ", " #!/bin/sh", "# !/bin/sh", "!#/bin/sh", "#/bin/sh", "\u{FEFF}#!/bin/sh", "//!/bin/sh",
        "echo hi", "# comment", "import os", "<!DOCTYPE html>", "# Title", "!/bin/sh", "#\t!/bin/sh",
    ]

    static func randomCase(_ text: String, _ rng: inout SplitMix64) -> String {
        String(text.map { Bool.random(using: &rng) ? Character($0.uppercased()) : Character($0.lowercased()) })
    }

    static func separator(_ rng: inout SplitMix64) -> String { spaces.randomElement(using: &rng)! }

    /// A path whose last component is an interpreter, with a version tail, a wrong case or a near-miss.
    static func word(_ rng: inout SplitMix64) -> String {
        let name: String
        switch Int.random(in: 0 ..< 10, using: &rng) {
        case 0 ... 5: name = interpreters.randomElement(using: &rng)! + versions.randomElement(using: &rng)!
        case 6: name = randomCase(interpreters.randomElement(using: &rng)!, &rng)
        case 7: name = interpreters.randomElement(using: &rng)! + ["x", "-3", "a", "_", "3a"].randomElement(using: &rng)!
        default: name = others.randomElement(using: &rng)!
        }
        return directories.randomElement(using: &rng)! + name
    }

    /// A first line with, now and then, a combining mark put in at a random scalar.
    static func firstLine(_ rng: inout SplitMix64) -> String {
        let line = plainFirstLine(&rng)
        guard Int.random(in: 0 ..< 4, using: &rng) == 0 else { return line }
        var scalars = Array(line.unicodeScalars)
        let mark = marks.randomElement(using: &rng)!.unicodeScalars.first!
        scalars.insert(mark, at: Int.random(in: 0 ... scalars.count, using: &rng))
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        return String(view)
    }

    static func plainFirstLine(_ rng: inout SplitMix64) -> String {
        switch Int.random(in: 0 ..< 13, using: &rng) {
        case 0 ... 4:
            let gap = Bool.random(using: &rng) ? "" : separator(&rng)
            let arguments = Bool.random(using: &rng) ? separator(&rng) + ["-f", "-e", "python", "node", "-u", "x=y"].randomElement(using: &rng)! : ""
            return "#!" + gap + word(&rng) + arguments
        case 5 ... 9:
            var line = "#!" + (Bool.random(using: &rng) ? "" : separator(&rng))
            line += Bool.random(using: &rng) ? "" : directories.randomElement(using: &rng)!
            line += ["env", "env", "env", "ENV", "envx"].randomElement(using: &rng)!
            for _ in 0 ..< Int.random(in: 0 ... 3, using: &rng) { line += separator(&rng) + envOptions.randomElement(using: &rng)! }
            if Int.random(in: 0 ..< 4, using: &rng) != 0 { line += separator(&rng) + word(&rng) }
            if Bool.random(using: &rng) { line += separator(&rng) + ["-u", "python", "sh"].randomElement(using: &rng)! }
            return line
        case 10: return "#!" + ["-", "-x", "=", "a=b", "/"].randomElement(using: &rng)! + separator(&rng) + word(&rng)
        default: return notShebangs.randomElement(using: &rng)!
        }
    }

    /// Random text, combining marks included.
    static func randomText(_ rng: inout SplitMix64, maxCount: Int) -> String { TextGenerator.string(&rng, maxCount: maxCount) }

    /// A text: a first line, a line end and more text. Text may also follow a first line that has no line end, and
    /// then it is part of the line.
    static func text(_ rng: inout SplitMix64) -> String {
        let line = firstLine(&rng)
        let terminator = terminators.randomElement(using: &rng)!
        let rest = terminator.isEmpty && Int.random(in: 0 ..< 4, using: &rng) != 0 ? "" : randomText(&rng, maxCount: 40)
        return line + terminator + rest
    }
}
