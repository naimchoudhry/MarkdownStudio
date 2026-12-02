import AppKit
import Foundation
import Testing
import RenderedPaneContract
import RenderedPane
import WebKit

// rendered-editing#6.5: the rendered pane keeps smart quotes, smart dashes and text replacement off, for Markdown and
// HTML pages.

@Suite("rendered-editing: automatic substitutions are off")
@MainActor
struct B2SubstitutionTests {
    static let actions = ["toggleAutomaticQuoteSubstitution:", "toggleAutomaticDashSubstitution:", "toggleAutomaticTextReplacement:"]

    /// What the web view's own menu validation says about `action`: the state it gives a menu item, or nil when the
    /// web view doesn't validate it.
    private func state(of action: String, in webView: WKWebView) -> NSControl.StateValue? {
        let item = NSMenuItem(title: action, action: NSSelectorFromString(action), keyEquivalent: "")
        item.state = .on
        for validator in ["validateUserInterfaceItem:", "validateMenuItem:"] {
            let selector = NSSelectorFromString(validator)
            guard webView.responds(to: selector), let method = webView.method(for: selector) else { continue }
            typealias Validate = @convention(c) (AnyObject, Selector, AnyObject) -> Bool
            _ = unsafeBitCast(method, to: Validate.self)(webView, selector, item)
            return item.state
        }
        return nil
    }

    private func expectAllOff(_ h: B2Host, _ what: String) async {
        h.focusPane()
        var states: [String: NSControl.StateValue?] = [:]
        let off = await b2Wait(timeout: .seconds(3)) {
            states = Dictionary(uniqueKeysWithValues: Self.actions.map { ($0, self.state(of: $0, in: h.host.webView)) })
            return states.values.allSatisfy { $0 == .off }
        }
        #expect(off, "clause 6.5: \(what): the menu items \(Self.actions) should validate against the pane's web view as off, got \(states)")
    }

    // clear-clause: rendered-editing#6.5
    @Test("rendered-editing#6.5: in a Markdown pane, Smart Quotes, Smart Dashes and Text Replacement validate as off")
    func markdownSubstitutionsOff() async throws {
        let h = await B2Host.ready(text: "x\n")
        await expectAllOff(h, "Markdown pane")
    }

    // clear-clause: rendered-editing#6.5
    @Test("rendered-editing#6.5: in an HTML page, Smart Quotes, Smart Dashes and Text Replacement validate as off")
    func htmlSubstitutionsOff() async throws {
        let h = await B2Host.ready(text: "<p>say</p>", content: .html(runsScripts: false))
        await expectAllOff(h, "HTML page")
    }

    // clear-clause: rendered-editing#6.5
    @Test("rendered-editing#6.5: a read-only-then-editable pane and a pane showing new text keep them off")
    func staysOffAfterNewText() async throws {
        let h = await B2Host.ready(text: "x\n")
        h.host.show("# Other\n\nnew text\n")
        await h.host.waitUntilShown()
        await expectAllOff(h, "Markdown pane after new text")
    }

    // clear-clause: rendered-editing#6.5
    @Test("rendered-editing#6.5: typing \"a\"--b's at the end of \"x\" writes \"x\\\"a\\\"--b's\\n\"", .disabled("BACKLOG: needs a key, visible window (the substitutions act on real key events in a key window; this environment has none, and a scripted insertText bypasses them). The menu-item validation tests above cover the setting itself"))
    func markdownTypingUnchanged() {}

    // clear-clause: rendered-editing#6.5
    @Test("rendered-editing#6.5: on an HTML page, typing \"hi\" after \"say\" in \"<p>say</p>\" writes \"<p>say\\\"hi\\\"</p>\"", .disabled("BACKLOG: needs a key, visible window (as above)"))
    func htmlTypingUnchanged() {}

    // clear-clause: rendered-editing#6.5
    @Test("rendered-editing#6.5: with the text replacement \"omw\" → \"On my way!\", typing \"omw.\" writes \"omw.\\n\"", .disabled("BACKLOG: needs a key, visible window, and the system's text replacement list (a user setting the evidence can't set)"))
    func textReplacementUnchanged() {}
}
