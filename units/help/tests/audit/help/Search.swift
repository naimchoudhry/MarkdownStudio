import Foundation
import Testing
import HelpContract
import Help

// Requirement 3: Searching the guide

private func section(_ id: String, _ title: String, _ markdown: String) -> GuideSection {
    GuideSection(id: id, title: title, symbol: "star", markdown: markdown)
}

/// Chapters A [s1 "Links" / "Use brackets", s2 "Tables" / "Pipes"], B [s3 "Code" / "Fenced links"].
private func sample() -> [GuideChapter] {
    [
        GuideChapter(id: "A", title: "Chapter A", sections: [section("s1", "Links", "Use brackets"), section("s2", "Tables", "Pipes")]),
        GuideChapter(id: "B", title: "Chapter B", sections: [section("s3", "Code", "Fenced links")]),
    ]
}

private func ids(_ chapters: [GuideChapter]) -> [[String]] { chapters.map { $0.sections.map(\.id) } }

// clear-clause: help#3.1
@Test("help#3.1: the search prompt")
func searchPrompt() {
    #expect(HelpWindows.searchPrompt == "Search the Guide", "clause 3.1: got \(HelpWindows.searchPrompt)")
}

// clear-clause: help#3.1
@Test("help#3.1: the sidebar has a search field showing the prompt in gray, and no search elsewhere", .disabled("BACKLOG: needs a UI scenario test"))
func searchField() {
    // Scenario: an empty search field in the guide sidebar shows "Search the Guide" in gray; the guide's detail
    // pane has no search of its own.
}

// clear-clause: help#3.2
@Test("help#3.2: example searches over two chapters")
func searchExamples() {
    let chapters = sample()
    let links = HelpUnit.filterGuide(chapters, query: "links")
    #expect(ids(links) == [["s1"], ["s3"]], "clause 3.2: \"links\" expected A[s1], B[s3], got \(ids(links))")
    #expect(links.map(\.id) == ["A", "B"], "clause 3.2: expected chapters A and B kept, got \(links.map(\.id))")
    let pipes = HelpUnit.filterGuide(chapters, query: "  PIPES ")
    #expect(ids(pipes) == [["s2"]], "clause 3.2: \"  PIPES \" expected A[s2], got \(ids(pipes))")
    #expect(pipes.map(\.id) == ["A"], "clause 3.2: expected only chapter A, got \(pipes.map(\.id))")
    #expect(HelpUnit.filterGuide(chapters, query: "zzz").isEmpty, "clause 3.2: \"zzz\" expected no chapters")
    let all = HelpUnit.filterGuide(chapters, query: "")
    #expect(all == chapters, "clause 3.2: \"\" expected every chapter and section, got \(ids(all))")
}

// clear-clause: help#3.2
@Test("help#3.2: spaces and tabs around the text are trimmed; a blank query lists everything")
func searchTrimming() {
    let chapters = sample()
    #expect(HelpUnit.filterGuide(chapters, query: "   ") == chapters, "clause 3.2: spaces only expected everything")
    #expect(HelpUnit.filterGuide(chapters, query: " \t \t") == chapters, "clause 3.2: spaces and tabs only expected everything")
    #expect(ids(HelpUnit.filterGuide(chapters, query: "\t links \t")) == [["s1"], ["s3"]], "clause 3.2: tabs around \"links\" expected trimming")
}

// clear-clause: help#3.2
@Test("help#3.2: matching ignores case but not accents")
func searchCaseNotAccents() {
    let chapters = [GuideChapter(id: "C", title: "C", sections: [section("c1", "Menu", "A café near the river")])]
    #expect(HelpUnit.filterGuide(chapters, query: "cafe").isEmpty, "clause 3.2: \"cafe\" must not match \"café\"")
    #expect(ids(HelpUnit.filterGuide(chapters, query: "CAFÉ")) == [["c1"]], "clause 3.2: \"CAFÉ\" expected to match \"café\"")
    #expect(ids(HelpUnit.filterGuide(chapters, query: "café")) == [["c1"]], "clause 3.2: \"café\" expected to match")
    #expect(ids(HelpUnit.filterGuide(chapters, query: "MENU")) == [["c1"]], "clause 3.2: the title matches too")
}

// clear-clause: help#3.2
@Test("help#3.2: results keep chapter and section order, never reordered by relevance")
func searchKeepsOrder() {
    let chapters = [
        GuideChapter(id: "A", title: "A", sections: [section("a1", "Zebra", "x"), section("a2", "x", "x x x x"), section("a3", "x marks", "")]),
        GuideChapter(id: "B", title: "B", sections: [section("b1", "x", "x")]),
        GuideChapter(id: "C", title: "C", sections: [section("c1", "none", "none")]),
        GuideChapter(id: "D", title: "D", sections: [section("d1", "X", "")]),
    ]
    let result = HelpUnit.filterGuide(chapters, query: "x")
    #expect(ids(result) == [["a1", "a2", "a3"], ["b1"], ["d1"]], "clause 3.2: expected order kept and empty chapter C left out, got \(ids(result))")
}

/// The tab and every Unicode space separator (general category Zs), written out from the clause.
private let trimmable: [Character] = [
    "\t", " ", "\u{00A0}", "\u{1680}", "\u{2000}", "\u{2001}", "\u{2002}", "\u{2003}", "\u{2004}", "\u{2005}", "\u{2006}",
    "\u{2007}", "\u{2008}", "\u{2009}", "\u{200A}", "\u{202F}", "\u{205F}", "\u{3000}",
]

/// The clause's trimming: the characters above removed at either end only.
private func trimmedOracle(_ query: String) -> String {
    var scalars = Array(query.unicodeScalars)
    let set = Set(trimmable.flatMap(\.unicodeScalars))
    while let last = scalars.last, set.contains(last) { scalars.removeLast() }
    while let first = scalars.first, set.contains(first) { scalars.removeFirst() }
    var view = String.UnicodeScalarView()
    view.append(contentsOf: scalars)
    return String(view)
}

// clear-clause: help#3.2
@Test("help#3.2: \"\\u{00A0}pipes\\u{3000}\" lists A [s2]; \"\\u{2003}\\t\" lists both chapters, all sections; \"use  brackets\" (two spaces) lists nothing")
func searchUnicodeSpaceExamples() {
    let chapters = sample()
    let pipes = HelpUnit.filterGuide(chapters, query: "\u{00A0}pipes\u{3000}")
    #expect(ids(pipes) == [["s2"]] && pipes.map(\.id) == ["A"], "clause 3.2: \"\\u{00A0}pipes\\u{3000}\" expected A [s2], got \(ids(pipes)) in \(pipes.map(\.id))")
    let blank = HelpUnit.filterGuide(chapters, query: "\u{2003}\t")
    #expect(blank == chapters, "clause 3.2: \"\\u{2003}\\t\" is blank and expected every chapter and section, got \(ids(blank))")
    let inner = HelpUnit.filterGuide(chapters, query: "use  brackets")
    #expect(inner.isEmpty, "clause 3.2: \"use  brackets\" (two spaces) must not match \"Use brackets\"; expected [], got \(ids(inner))")
}

// clear-clause: help#3.2
@Test("help#3.2: every Unicode space separator and the tab is trimmed at either end, alone or together")
func searchEveryTrimmableCharacter() {
    let chapters = sample()
    for character in trimmable {
        let text = String(character)
        let around = HelpUnit.filterGuide(chapters, query: text + "pipes" + text)
        #expect(ids(around) == [["s2"]], "clause 3.2: U+\(String(character.unicodeScalars.first!.value, radix: 16, uppercase: true)) around \"pipes\" expected A [s2], got \(ids(around))")
        let blank = HelpUnit.filterGuide(chapters, query: text + text)
        #expect(blank == chapters, "clause 3.2: U+\(String(character.unicodeScalars.first!.value, radix: 16, uppercase: true)) only expected every chapter and section, got \(ids(blank))")
    }
    let mixed = HelpUnit.filterGuide(chapters, query: "\u{3000}\t\u{00A0} LINKS \u{2003}\u{202F}\t")
    #expect(ids(mixed) == [["s1"], ["s3"]], "clause 3.2: mixed spaces around \"LINKS\" expected A [s1], B [s3], got \(ids(mixed))")
}

// clear-clause: help#3.2
@Test("help#3.2: must not remove white space from inside the search text, and a character that is not a space separator is not trimmed")
func searchKeepsInnerWhiteSpace() {
    let chapters = [GuideChapter(id: "A", title: "A", sections: [
        section("one", "One", "use brackets"), section("two", "Two", "use  brackets"), section("three", "Three", "use\u{00A0}brackets"), section("four", "Four", "usebrackets"),
    ])]
    func found(_ query: String) -> [String] { HelpUnit.filterGuide(chapters, query: query).flatMap(\.sections).map(\.id) }
    #expect(found("use brackets") == ["one"], "clause 3.2: \"use brackets\" expected [one], got \(found("use brackets"))")
    #expect(found(" use  brackets ") == ["two"], "clause 3.2: inner double space expected [two], got \(found(" use  brackets "))")
    #expect(found("use\u{00A0}brackets") == ["three"], "clause 3.2: inner no-break space expected [three], got \(found("use\u{00A0}brackets"))")
    #expect(found("usebrackets") == ["four"], "clause 3.2: no space expected [four], got \(found("usebrackets"))")
    // U+200B (zero width space) is not a space separator, so it stays and matches nothing here.
    #expect(found("\u{200B}use brackets").isEmpty, "clause 3.2: U+200B is not trimmed; expected [], got \(found("\u{200B}use brackets"))")
}

// clear-clause: help#3.2
@Test("help#3.2: filtering agrees with a simple oracle on generated guides and queries (property)")
func searchProperty() {
    var rng = SeededGenerator()
    let seed = rng.seed
    let words = ["links", "Tables", "CAFÉ", "café", "Code", "pipes", "a", "B", "zz", "|", "**", "# x", "ab c"]
    func text(_ rng: inout SeededGenerator) -> String {
        (0..<Int.random(in: 0...4, using: &rng)).map { _ in words.randomElement(using: &rng)! }.joined(separator: " ")
    }
    for _ in 0..<150 {
        var counter = 0
        let chapters = (0..<Int.random(in: 0...4, using: &rng)).map { c in
            GuideChapter(id: "c\(c)", title: text(&rng), sections: (0..<Int.random(in: 0...4, using: &rng)).map { _ in
                counter += 1
                return section("s\(counter)", text(&rng), text(&rng))
            })
        }
        let edge = { (rng: inout SeededGenerator) -> String in
            (0..<Int.random(in: 0...2, using: &rng)).map { _ in String(trimmable.randomElement(using: &rng)!) }.joined()
        }
        // Trimmable characters at both ends (sometimes none), the words between, sometimes with extra inner spaces.
        let inner = Bool.random(using: &rng) ? "" : words.randomElement(using: &rng)! + (Bool.random(using: &rng) ? "" : String(trimmable.randomElement(using: &rng)!) + words.randomElement(using: &rng)!)
        let query = edge(&rng) + inner + edge(&rng)
        let trimmed = trimmedOracle(query)
        let expected: [GuideChapter] = trimmed.isEmpty ? chapters : chapters.compactMap { chapter in
            let kept = chapter.sections.filter { $0.title.lowercased().contains(trimmed.lowercased()) || $0.markdown.lowercased().contains(trimmed.lowercased()) }
            return kept.isEmpty ? nil : GuideChapter(id: chapter.id, title: chapter.title, sections: kept)
        }
        let actual = HelpUnit.filterGuide(chapters, query: query)
        #expect(actual == expected, "clause 3.2: query \(query.debugDescription) expected \(ids(expected)), got \(ids(actual)) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: help#3.2
@Test("help#3.2: searching the real guide by a section's title finds that section, and the empty search is the whole guide")
func searchRealGuide() {
    let chapters = HelpUnit.guideChapters
    #expect(HelpUnit.filterGuide(chapters, query: "") == chapters, "clause 3.2: empty search expected the whole guide")
    for section in chapters.flatMap(\.sections) {
        let found = HelpUnit.filterGuide(chapters, query: section.title).flatMap(\.sections).map(\.id)
        #expect(found.contains(section.id), "clause 3.2: searching \"\(section.title)\" expected to list \(section.id), got \(found)")
    }
}

// clear-clause: help#3.2
@Test("help#3.2: arbitrary queries never crash and only ever drop sections and chapters (fuzz)")
func searchFuzz() {
    var rng = SeededGenerator()
    let seed = rng.seed
    let chapters = HelpUnit.guideChapters
    let allIDs = Set(chapters.flatMap(\.sections).map(\.id))
    for _ in 0..<200 {
        var scalars = String.UnicodeScalarView()
        for _ in 0..<Int.random(in: 0...30, using: &rng) {
            if let scalar = Unicode.Scalar(UInt32.random(in: 0...0x2FFFF, using: &rng)) { scalars.append(scalar) }
        }
        let query = String(scalars)
        let result = HelpUnit.filterGuide(chapters, query: query)
        let resultIDs = result.flatMap(\.sections).map(\.id)
        #expect(Set(resultIDs).isSubset(of: allIDs), "clause 3.2: result lists a section outside the guide for \(query.debugDescription) (CLEAR_SEED=\(seed))")
        #expect(result.allSatisfy { !$0.sections.isEmpty }, "clause 3.2: an empty chapter was listed for \(query.debugDescription) (CLEAR_SEED=\(seed))")
        let order = chapters.flatMap(\.sections).map(\.id).filter(Set(resultIDs).contains)
        #expect(resultIDs == order, "clause 3.2: sections out of order for \(query.debugDescription) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: help#3.3
@Test("help#3.3: searching doesn't change the guide's selection")
func searchKeepsSelection() {
    let navigation = HelpUnit.makeGuideNavigation()
    navigation.selection = "tables"
    _ = HelpUnit.filterGuide(HelpUnit.guideChapters, query: "links")
    #expect(navigation.selection == "tables", "clause 3.3: expected the selection kept at tables, got \(String(describing: navigation.selection))")
    #expect(HelpUnit.displayedGuideSection(for: navigation.selection).id == "tables", "clause 3.3: expected Tables still shown")
}

// clear-clause: help#3.3
@Test("help#3.3: a section hidden by the search stays shown in the detail", .disabled("BACKLOG: needs a UI scenario test"))
func searchKeepsDetail() {
    // Scenario: showing Tables, type "links" in the search field -> Tables is still shown (not listed in the
    // sidebar), selection and detail unchanged.
}

// Requirement 4: Version History

// clear-clause: help#4.1
@Test("help#4.1: Version History window id, title and sizes")
func versionWindowConstants() {
    #expect(HelpWindows.versionHistoryWindowID == "version-history", "clause 4.1: got \(HelpWindows.versionHistoryWindowID)")
    #expect(HelpWindows.versionHistoryWindowTitle == "Version History", "clause 4.1: got \(HelpWindows.versionHistoryWindowTitle)")
    #expect(HelpWindows.versionHistoryDefaultWidth == 720 && HelpWindows.versionHistoryDefaultHeight == 760,
            "clause 4.1: expected 720 x 760, got \(HelpWindows.versionHistoryDefaultWidth) x \(HelpWindows.versionHistoryDefaultHeight)")
    #expect(HelpWindows.versionHistoryMinWidth == 480 && HelpWindows.versionHistoryMinHeight == 400,
            "clause 4.1: expected minimum 480 x 400, got \(HelpWindows.versionHistoryMinWidth) x \(HelpWindows.versionHistoryMinHeight)")
}

// clear-clause: help#4.1
@Test("help#4.1: the Version History window is single, read-only and at the app's zoom and appearance", .disabled("BACKLOG: needs a UI scenario test"))
func versionWindowScenario() {
    // Scenario: open Version History -> one window "Version History" at 720 x 760 (min 480 x 400) showing the
    // page rendered read-only; its text can't be edited; zoom and dark mode apply.
}

private func releaseHeadings(_ markdown: String) -> [String] {
    markdown.components(separatedBy: "\n").filter { $0.hasPrefix("## ") }
}

// clear-clause: help#4.7
@Test("help#4.7: the page starts with the title, the running version and the newest release")
func versionPageStart() {
    let markdown = HelpUnit.versionHistoryMarkdown(currentVersion: "2.1.4 (13)")
    let prefix = "# Version History\n\nYou're using Markdown Studio **2.1.4 (13)**.\n\n## 2.1.4 — December 2026"
    #expect(markdown.hasPrefix(prefix), "clause 4.7: expected prefix \(prefix.debugDescription), got \(markdown.prefix(prefix.count + 10).debugDescription)")
}

// clear-clause: help#4.7
@Test("help#4.7: releases run 2.1.4, 2.1.3, 2.1.2, 2.1, 2.0, 1.7, 1.5, 1.4, 1.3, 1.2, 1.1, 1.0, newest first, each as \"## <version> — <Month Year>\"")
func versionPageOrder() {
    let headings = releaseHeadings(HelpUnit.versionHistoryMarkdown(currentVersion: "2.1.4 (13)"))
    let versions = headings.map { $0.dropFirst(3).components(separatedBy: " — ").first ?? "" }
    let expected = ["2.1.4", "2.1.3", "2.1.2", "2.1", "2.0", "1.7", "1.5", "1.4", "1.3", "1.2", "1.1", "1.0"]
    #expect(versions == expected, "clause 4.7: expected release order \(expected.joined(separator: ", ")), got \(versions)")
    let months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    var dates: [Int] = []   // year * 12 + month index, per heading
    for heading in headings {
        let parts = heading.dropFirst(3).components(separatedBy: " — ")
        let dateParts = parts.count == 2 ? parts[1].components(separatedBy: " ") : []
        let month = dateParts.count == 2 ? months.firstIndex(of: dateParts[0]) : nil
        #expect(parts.count == 2 && month != nil && Int(dateParts[1]) != nil,
                "clause 4.7: heading \(heading.debugDescription) expected \"## <version> — <Month Year>\"")
        if let month, dateParts.count == 2, let year = Int(dateParts[1]) { dates.append(year * 12 + month) }
    }
    // Must not: list releases oldest first.
    #expect(dates == dates.sorted(by: >), "clause 4.7: releases expected newest first by their dates, got \(headings)")
}

// clear-clause: help#4.7
@Test("help#4.7: the running version appears in the preamble for any version text (property)")
func versionPageProperty() {
    var rng = SeededGenerator()
    let seed = rng.seed
    let alphabet = Array("0123456789.()? abcXYZ-")
    for _ in 0..<120 {
        let version = String((0..<Int.random(in: 0...10, using: &rng)).map { _ in alphabet.randomElement(using: &rng)! })
        let markdown = HelpUnit.versionHistoryMarkdown(currentVersion: version)
        let prefix = "# Version History\n\nYou're using Markdown Studio **\(version)**.\n\n## "
        #expect(markdown.hasPrefix(prefix), "clause 4.7: version \(version.debugDescription) expected preamble \(prefix.debugDescription), got \(markdown.prefix(prefix.count + 5).debugDescription) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: help#4.3
@Test("help#4.3: version text from the bundle's info dictionary")
func versionTextExamples() {
    #expect(HelpUnit.versionText(bundleInfo: ["CFBundleShortVersionString": "1.7", "CFBundleVersion": "12"]) == "1.7 (12)", "clause 4.3: expected 1.7 (12)")
    #expect(HelpUnit.versionText(bundleInfo: ["CFBundleShortVersionString": "1.7"]) == "1.7 (?)", "clause 4.3: got \(HelpUnit.versionText(bundleInfo: ["CFBundleShortVersionString": "1.7"]))")
    #expect(HelpUnit.versionText(bundleInfo: ["CFBundleVersion": "12"]) == "? (12)", "clause 4.3: got \(HelpUnit.versionText(bundleInfo: ["CFBundleVersion": "12"]))")
    #expect(HelpUnit.versionText(bundleInfo: nil) == "? (?)", "clause 4.3: got \(HelpUnit.versionText(bundleInfo: nil))")
    #expect(HelpUnit.versionText(bundleInfo: [:]) == "? (?)", "clause 4.3: got \(HelpUnit.versionText(bundleInfo: [:]))")
}

// clear-clause: help#4.3
@Test("help#4.3: any short version and build combine as \"<short> (<build>)\", never empty (property)")
func versionTextProperty() {
    var rng = SeededGenerator()
    let seed = rng.seed
    let alphabet = Array("0123456789.abc-")
    for _ in 0..<150 {
        func random() -> String { String((0..<Int.random(in: 1...6, using: &rng)).map { _ in alphabet.randomElement(using: &rng)! }) }
        let short = Bool.random(using: &rng) ? random() : nil
        let build = Bool.random(using: &rng) ? random() : nil
        var info: [String: Any] = ["Other": "x"]
        if let short { info["CFBundleShortVersionString"] = short }
        if let build { info["CFBundleVersion"] = build }
        let expected = "\(short ?? "?") (\(build ?? "?"))"
        let actual = HelpUnit.versionText(bundleInfo: info)
        #expect(actual == expected, "clause 4.3: \(info) expected \(expected), got \(actual) (CLEAR_SEED=\(seed))")
    }
}
