import Foundation
import Testing

/// Loads `source` into a fresh page, runs `edit`, and returns the source the page wrote back (nil: nothing written).
@MainActor
func b3Edit(_ source: String, editable: Bool = true, timeout: Duration = .milliseconds(900),
            _ edit: (B3Page) async throws -> Void) async throws -> String? {
    let page = B3Page()
    defer { page.tearDown() }
    try await page.load(source, editable: editable)
    try await edit(page)
    return await page.nextSource(timeout: timeout)
}

/// Like `b3Edit`, for edits that must write nothing: returns every source written during `quiet`.
@MainActor
func b3EditWritesNothing(_ source: String, quiet: Duration = .milliseconds(450),
                         _ edit: (B3Page) async throws -> Void) async throws -> [String] {
    let page = B3Page()
    defer { page.tearDown() }
    try await page.load(source)
    try await edit(page)
    return await page.writes(during: quiet)
}

func b3Show(_ s: String?) -> String { s.map { $0.debugDescription } ?? "nil (nothing written)" }

/// The spec's running example (html-pages#2.2), without a final line break.
let b3Doc = """
<!doctype html>
<html>
  <head>
    <title>T</title>
    <script src='a.js'></script>
  </head>
  <body>
    <!-- note -->
    <p class='x'>Hello &copy; world</p>
    <p>Second</p>
    <script>var x = 1 < 2;</script>
  </body>
</html>
"""

let b3ScriptHead = "<script src='a.js'></script>"
let b3ScriptBody = "<script>var x = 1 < 2;</script>"
