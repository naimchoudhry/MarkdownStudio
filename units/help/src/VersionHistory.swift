// clear-implements: help#4.1
// clear-implements: help#4.3
// clear-implements: help#4.7
import HelpContract
import SwiftUI

/// Help ▸ Version History: what changed in each release, newest first.
struct VersionHistoryView: View {
    let markdown: String
    /// Shows Markdown read-only at the app's zoom (the rendered pane's read-only view, wired by the app).
    let render: (String) -> AnyView

    var body: some View {
        render(markdown)
            .frame(minWidth: HelpWindows.versionHistoryMinWidth, minHeight: HelpWindows.versionHistoryMinHeight)
    }
}

enum VersionHistory {
    /// The version of this copy of the app, as shown in About Markdown Studio.
    static func currentVersion(bundleInfo info: [String: Any]?) -> String {
        let version = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(version) (\(build))"
    }

    static func markdown(currentVersion: String) -> String {
        "# Version History\n\nYou're using Markdown Studio **\(currentVersion)**.\n\n" + releases
    }

    private static let releases = #"""
    ## 2.1.4 — December 2026

    - A script without an extension, such as `deploy` or `run-tests`, is coloured by the `#!` line it starts with: `#!/usr/bin/env python3` opens it as Python, and shell, JavaScript (Node), Ruby and Swift scripts are recognised the same way. Before, it opened as plain text.
    - The colours follow that line as you edit it. A new document stays Markdown until you save it, then goes by its name in the same way.

    ## 2.1.3 — December 2026

    - Markdown Studio Guide in the Help menu no longer has a keyboard shortcut. macOS uses ⌘? for its own Show Help menu shortcut, and took it away from the guide the first time the Help menu was opened. Open the guide with Help ▸ Markdown Studio Guide.

    ## 2.1.2 — December 2026

    - A regular-expression search in the Markdown pane, an HTML page's source or a text or code file is stopped after 5 seconds, and the find bar says "Search took too long". Before, some patterns, such as `(a+)+b` over a long run of a's, could search there for ever, and the app froze until it was forced to quit, losing unsaved changes.

    ## 2.1 — December 2026

    - **Front matter:** a document that starts with front matter (a block of `name: value` lines between two `---` lines, as many tools put at the top of a file) shows its fields in a quiet panel at the top of the rendered pane, names beside values, instead of as a rule and a heading.
    - Editing in the rendered pane keeps the front matter exactly as it was. Before, any edit there could turn its fields into a heading in the saved file.
    - The panel can't be edited or selected there: Select All and typing replace only the text below it, and Replace and Replace All leave it alone. Change or copy front matter in the Markdown pane.
    - Saving, closing a window or quitting with ⌘S, ⌘W or ⌘Q straight after typing in the rendered pane keeps what you typed. Before, an edit made a split second before the shortcut could be left out of the saved file, and closing or quitting lost it.

    ## 2.0 — December 2026

    Markdown Studio has been rebuilt from the ground up. Every feature is now written down as a set of precise rules, and checked by more than 1,400 automatic tests written separately from the app's code. Along the way, many small faults were found and fixed.

    **Safer links and pages**

    - Clicking a link in Help, Version History or an HTML page with its scripts running opens only web and mail links in your browser or mail app. A link to another file opens it in Markdown Studio, never running it or opening it in another app. Other kinds of links do nothing.
    - Links that would run a script (`javascript:`) never run, in any pane, and disguised ones are caught too.
    - A plain click on a link inside raw HTML in a Markdown document no longer opens it.
    - A folder you've allowed for images no longer gives access through a shortcut (symbolic link) inside it that points somewhere else.
    - Smart quotes, smart dashes and text replacement are off in the rendered pane, so nothing you type there is changed when it's saved.

    **Editing**

    - Editing an HTML page whose tags overlap (such as `<b><p>x</b>y</p>`) no longer duplicates text or loses end tags in the saved file.
    - Files that start with a byte order mark keep it when saved.
    - In regular-expression find, `^` and `$` match at the start and end of every line, as the guide says, in both panes.
    - Code Block → Body no longer turns the code into inline code, Return inside a code block no longer splits it, and Inline Code toggles off again.
    - ⇧Tab outdents nested lists written in Markdown, and pasting plain text inside a line works.
    - Editing an HTML page no longer rewrites `&quot;` in text you didn't touch.
    - Pasted rich text arrives as plain characters, and read-only panes ignore formatting commands.
    - Choosing an outline level that hides the insertion point moves it to the end of the nearest visible title, instead of losing it.

    **Windows and panes**

    - Link Scrolling is one setting for all windows: switching it in one window switches it everywhere.
    - ⌘= zooms in, as well as ⌘+.
    - The header says "1 word" and "1 line" (not "1 words").
    - Scrolling linked panes to the top of a document shows the very top, and the first linked scroll is no longer dropped.
    - A window is placed only once, and moving the divider is no longer undone.
    - The find bar's count resets when it closes, and an invalid pattern keeps its error while you edit it.
    - `0xFF_u8` and similar numbers are coloured as one number.

    ## 1.7 — November 2026

    - **Edit HTML pages side by side:** `.html` files open with their source on the left and the page itself on the right, as a browser shows it. Edit either side: edits on the page change only the part of the source you edited, so the file's indentation, comments and everything else stay as you wrote them.
    - The formatting toolbar works on HTML pages too: text styles, bold, italic, strikethrough, code, lists, quotes, links and rules.
    - **Run Scripts:** a page's scripts are off while you edit it. Turn them on with the button at the right of the toolbar to see the page as it runs; editing on the page pauses while they do.
    - The HTML pane has the same paper-textured gray background as the Markdown pane.
    - Linked scrolling, find & replace, zoom and the Hide HTML Pane button work as they do for Markdown.

    ## 1.5 — November 2026

    - **Pinch to zoom:** pinch on the trackpad to make the text larger or smaller, smoothly, in both panes, the guide and this window. It snaps to 100% when you're close.
    - **Fold JSON:** collapse any object or array in a `.json` file to `{…}` or `[…]` with the arrows beside the text, or all at once with Fold All and Unfold All in the header. The file itself is unchanged.
    - Large code files (over 2 MB, up to 20 MB) are now coloured too, in the background so typing stays quick.
    - Text and code files, such as `.swift` or `.json`, have a plain white background; the paper-textured gray is kept for Markdown.
    - The find bar's **Markdown / Rendered** switch only appears when both panes are showing, not for text and code files or while the Markdown pane is hidden.
    - Files without an extension, such as `README`, `LICENSE` or an executable script, can be opened with Finder's **Open With ▸ Markdown Studio**. They open as plain text.

    ## 1.4 — November 2026

    - **Status bar** along the bottom of the window, with the document's full path, which you can select and copy. Turn it on or off with **View ▸ Show Status Bar** (⌘/).
    - The **Revert** menu has moved from the window toolbar to the right end of the status bar. It still appears only once the document has changed.
    - The Show/Hide Markdown Pane button shows which way the pane will go: a panel with a left arrow to hide it, and with a right arrow to bring it back. It's orange only while the pane is hidden.

    ## 1.3 — November 2026

    **Text and code files**

    - Open any text file for quick editing, not just Markdown: plain text, source code and config files such as `.txt`, `.swift`, `.py`, `.json` and `.zshrc`.
    - These files get a single source pane, without the rendered pane, headed with the file's format: **Swift**, **JSON**, **Python** and so on, with a line count.
    - Code is coloured in Xcode's colours, as you type. Swift, Python, JavaScript, TypeScript, JSON, shell scripts, HTML, XML, CSS, C, C++, Objective-C, Java, Kotlin, C#, Go, Rust, Ruby, SQL, YAML and diffs are recognised from the file's extension or name.
    - Files are saved back exactly as they were, with the same name and type.
    - Open any text file from Terminal with `open -a MarkdownStudio <file>`.

    **Also new**

    - Images next to a document, with relative paths such as `docs/images/photo.png`, are shown in the rendered pane. Allow access to their folder once, from the bar above the rendered pane, and Markdown Studio remembers it.
    - **Revert** button in the window toolbar (shown once the document has changed), and File ▸ Revert to Last Opened (⌥⌘Z): go back to the document as it was when opened in that tab, to the last save, or browse all earlier versions. Each tab keeps its own.
    - Markdown documents open with the rendered pane taking two thirds of the window and the Markdown pane one third.
    - Help ▸ Version History (this window).
    - The Show/Hide Markdown Pane button is easier to spot, in the app's accent colour.
    - The **+** button in the tab bar asks whether to create a new document or open existing ones, in new tabs.
    - The Show File Path button has a new path icon, so it no longer looks like an Open button.

    **Fixes**

    - The View ▸ Show Tab Bar setting is remembered again.
    - Showing the Markdown pane again no longer jumps both panes back to the top of the document when scrolling is linked.
    - Typing and Undo (⌘Z) in the rendered pane no longer make it jump, for example near the end of a document.

    ## 1.2 — November 2026

    - **Hide the Markdown pane** to see only the formatted document. Use the button at the left of the Markdown pane's header, **View ▸ Show or Hide Markdown Pane**, or ⌃⌘M. While it's hidden, the button sits at the start of the formatting toolbar.
    - Each tab keeps its own layout, so you can hide the Markdown pane in one tab and keep both panes in another.
    - The pane comes back at its previous width, scrolled to the same place as the rendered pane.
    - The Markdown pane has a soft, paper-textured light gray background.

    ## 1.1 — October 2026

    - **Syntax colouring** for fenced code blocks in the rendered pane, in Xcode's light and dark colours. Name the language after the opening fence, for example ```` ```swift ````.

    ## 1.0 — October 2026

    The first release.

    - **Two editable panes:** Markdown source on the left and the formatted document on the right, each updating the other as you type.
    - **Formatting toolbar** with text styles (Body, Title 1–6, Code Block), bold, italic, strikethrough, inline code, bullet styles, numbered lists, checklists, block quotes, links and horizontal rules.
    - **Copy and paste** that understands Markdown.
    - **Find & Replace** in either pane, with match case, whole words, wrap around and regular expressions.
    - **Linked scrolling** to keep both panes aligned, line for line.
    - **Collapsible sections** and an **outline view** showing only Titles 1–N.
    - **Zoom**, **Dark Mode** (On, Off or System Default) and **file paths** in the window title and tabs.
    - **Tabs or windows** for opened documents.
    - **Markdown Studio Guide** in the Help menu, with a complete Markdown syntax reference.
    """#
}
