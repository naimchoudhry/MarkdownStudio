import Foundation

/// Random file paths for property tests, including spaces, accents, CJK, emoji and dots in names.
enum PathGenerator {
    static let names = ["Notes", "Projects", "a b", "café", "日本語", "x.y", "docs", "emoji🎉", "My Folder", "v1.2", "A", "zz", "tmp", "Users", "sam", "samantha", ".hidden", "ünï"]
    static let files = ["todo.md", "a.md", "README", "notes.txt", "Ünï.swift", "x y.json", "日本.md", "f", "very-long-file-name-for-testing.markdown"]
    static let homes = ["/Users/sam", "/home/kim", "/Users/a b", "/h"]

    static func path(_ rng: inout SplitMix64, home: String) -> String {
        var parts: [String] = []
        switch Int.random(in: 0 ..< 4, using: &rng) {
        case 0: parts = String(home.dropFirst()).split(separator: "/").map(String.init)
        case 1: parts = ["Volumes", "Disk"]
        case 2: parts = [String(home.dropFirst()) + "x"]
        default: parts = []
        }
        for _ in 0 ..< Int.random(in: 0 ... 5, using: &rng) { parts.append(names.randomElement(using: &rng)!) }
        parts.append(files.randomElement(using: &rng)!)
        return "/" + parts.joined(separator: "/")
    }
}
