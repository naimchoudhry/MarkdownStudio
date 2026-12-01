import Foundation

/// Words: maximal runs of scalars that aren't Unicode White_Space.
func oracleWordCount(_ text: String) -> Int {
    var count = 0
    var inWord = false
    for scalar in text.unicodeScalars {
        if scalar.properties.isWhitespace {
            inWord = false
        } else if !inWord {
            inWord = true
            count += 1
        }
    }
    return count
}

/// Lines: none for empty text, else line feeds plus one, less one when the text ends with a line feed.
func oracleLineCount(_ text: String) -> Int {
    let scalars = Array(text.unicodeScalars)
    if scalars.isEmpty { return 0 }
    let feeds = scalars.filter { $0 == "\n" }.count
    return feeds + 1 - (scalars.last == "\n" ? 1 : 0)
}

/// Text built from an alphabet that stresses whitespace and line endings.
func randomText(_ rng: inout SeededGenerator, maxLength: Int = 40) -> String {
    let pieces: [String] = [
        "a", "b", "word", "é", "😀", "**", "#", "-", " ", "  ", "\t", "\n", "\r", "\r\n", "\n\n",
        "\u{00A0}", "\u{2003}", "\u{3000}", "\u{0085}", "\u{2028}", "\u{2029}", "\u{200B}", "\u{FEFF}", "\u{000B}", "\u{000C}",
    ]
    let length = Int.random(in: 0...maxLength, using: &rng)
    return (0..<length).map { _ in pieces.randomElement(using: &rng)! }.joined()
}
