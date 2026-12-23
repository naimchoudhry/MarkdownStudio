# Environment facts

Facts about the platform and toolchain that every role needs, the auditor included. Facts only, never a reading
of a clause. A person changes this file through a process delta. Each fact says how it was established.

## Toolchain (read from this Mac on 9 December 2026)

- macOS 27.0.1 (26A434) on Apple silicon, Xcode 27.2 (27B52), Apple Swift 6.4.2, Python 3.9.6, git 2.54.0.
- The units package (`units/Package.swift`, tools version 6.2) builds with default actor isolation `MainActor`
  and the upcoming features `NonisolatedNonsendingByDefault` and `InferIsolatedConformances`. Swift Testing
  `@Test` functions in the audit targets are therefore main-actor isolated unless marked otherwise.
- Run the evidence with `clear/bin/clear evidence <spec>`, or `cd units && swift test --filter '<Module>Audit'`.
  `swift test` is not sandboxed. The app itself is sandboxed; the tests are not.
- Swift Testing's `.timeLimit(_:)` trait takes whole minutes: in Xcode 27.2's `Testing.swiftinterface`,
  `TimeLimitTrait.Duration` offers `.minutes(_:)`, and `.seconds`, `.milliseconds` and the rest are marked
  unavailable ("Time limit must be specified in minutes"). `clear/bin/clear` holds each test to its spec's
  `time_limit` in seconds, from the duration Swift Testing reports for it.
- In a full run of all 17 specs' evidence on 9 December 2026 (seed 424242), the slowest test took 34.5 s
  (`html-pages#2.10`, a property test over generated pages), and the run took about 10 minutes.

## The runner (9 December 2026)

- `launchctl managername` prints `Aqua` in a process started from the logged-in desktop session; `clear/bin/clear`
  reads it to decide that this runner provides `display`.

## Building with Xcode 26 (9 December 2026)

- Xcode 26.4's SwiftPM (Swift 6.3.1) generates the package's `resource_bundle_accessor.swift` with
  `static let module`, where Xcode 27's has `static nonisolated let module`. Under default isolation `MainActor`,
  `Bundle.module` is then main-actor isolated, and nonisolated code that reads it doesn't build. Established from
  the owner's build log on an Xcode 26.4 Mac, and reproduced here with the swift.org 6.3.1 toolchain's SwiftPM
  (`~/Library/Developer/Toolchains`).
- Swift 6.3.1's optimiser crashed in a Release build while inlining into the deinit of a generic class
  (`DocumentRegistry`); `@_optimize(none)` on that deinit avoided it. Reproduced with the same toolchain.

## Regular expressions (observed 9 December 2026 with probe programs on this Mac, for MS-3)

- `NSRegularExpression` (ICU) never returned from matching `^+?é` or `^+?b` (a lazy repeat of `^`, then an element
  that fails) against any non-empty text tried, even "x", with or without case-insensitivity. `^+?` alone returns
  at once. `(a+)+b` over 28 "a"s was still matching after 0.2 s, and each further "a" doubles the time.
- With `.reportProgress`, `enumerateMatches(in:options:range:using:)` calls its block, with a nil match, about every
  60 µs during such a match: 3,150 calls in 0.2 s for `^+?é` over "x". Setting `stop` there ends the match at once.
  The same holds for `(^)+?x`, `(?:^)+?x` and `(a+)+b`.
- In an ordinary search the calls cost little: `abc` over 140,000 characters, 20,000 matches and 100,001 calls,
  took 0.004 s.

## WebKit in tests (observed 2 December 2026 with a probe program on this Mac, for CLEARView's evidence)

- A `WKWebView` works offscreen, without a window, in a process run from a logged-in desktop session. Navigation
  delegate callbacks (`didFinish`) arrive; `evaluateJavaScript` and `callAsyncJavaScript` work.
- Setting `webView.appearance = NSAppearance(named: .darkAqua)` on an offscreen web view switches the page's
  `prefers-color-scheme` to dark within about 300 ms; `.aqua` switches it back. Poll rather than assume.
- `element.click()` run through `evaluateJavaScript` dispatches a click event that page listeners receive (with
  `isTrusted` false). A message posted with `window.webkit.messageHandlers.<name>.postMessage(…)` reaches the
  Swift handler asynchronously, on the main actor, after `evaluateJavaScript` returns: wait for it by polling with
  a time-out.

## File system (observed 2 and 8 December 2026 with probe programs on this Mac, for CLEARView's evidence)

- `FileManager.default.temporaryDirectory` is under `/var/folders/…`, and `/var` is a symbolic link to
  `/private/var`. Two URLs for the same folder can differ only in that prefix; compare paths only after choosing
  one form.
- The volume is APFS and ignores case in file names: writing `z.swift` into a folder that holds `Z.swift` wrote to
  `Z.swift`, and the folder listed that one file.

## Menus (observed 16 December 2026 on macOS 27.0.1, for MS-4)

- macOS keeps ⌘? (⇧⌘/) for its own Show Help menu shortcut. An item of the Help menu that has it loses it when the menu
  is first opened, and stays without. ⌥⌘/ stayed. A test that reads the menu before it is opened doesn't see this.

## Temporary folders (observed 23 December 2026 on macOS 27.3 with a probe program and a test, for PROC-21)

- `FileManager.default.temporaryDirectory` and `NSTemporaryDirectory()` ignore the `TMPDIR` variable and give the user's
  own temporary folder. A program that wants the folder `TMPDIR` names reads the variable.
