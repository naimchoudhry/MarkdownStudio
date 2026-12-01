import Foundation
import Testing
import MarkdownEditingContract

/// The example document D of the outline-folding spec.
let b2D = "intro\n\n# A\n\ntext a\n\n## A1\n\ntext a1\n\n### A1x\n\nx\n\n# B\n\ntext b\n"

let b2DOpen = "intro | A | text a | A1 | text a1 | A1x | x | B | text b"
let b2DAllFolded = "intro | A[folded] | (text a) | (A1) | (text a1) | (A1x) | (x) | B[folded] | (text b)"

extension B2EditorPage {
    func outline(_ v: MarkdownOutlineValue) async throws { try await command(.outline, v.rawValue) }
    func foldClick(_ heading: String) async throws -> Bool { try await bool("return __b2.foldClick(h);", ["h": heading]) }
    func waitShape(_ expected: String, timeout ms: Int = 600) async throws -> String {
        var s = try await shape()
        let end = ContinuousClock.now + .milliseconds(ms)
        while s != expected && ContinuousClock.now < end { await b2Sleep(20); s = try await shape() }
        return s
    }
    func outlineState(_ expected: Int) async -> Int? {
        _ = await b2Wait(timeout: .milliseconds(600)) { sink.decodedStates.last?.outline == expected }
        return sink.decodedStates.last?.outline
    }
}

@MainActor
func b2OpenD(editable: Bool = true) async throws -> B2EditorPage {
    let page = try await B2EditorPage.make(editable: editable)
    try await page.setMarkdown(b2D)
    return page
}
