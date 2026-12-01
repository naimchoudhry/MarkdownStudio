// linked-scrolling#1.1-1.5, 2.1-2.3: the menu model and the stored settings.
import Foundation
import Testing
import LinkedScrolling
import LinkedScrollingContract

@Suite("linked-scrolling settings and menu")
struct DLinkedScrollingSettingsTests {
    // clear-clause: linked-scrolling#1.4
    @Test("linked-scrolling#1.4: View menu items for an HTML page")
    func viewMenuHTML() {
        let expected = [
            LinkedScrollingMenuItem(command: .toggleLinking, title: "Toggle Linked Scrolling", shortcutKey: "l"),
            LinkedScrollingMenuItem(command: .alignRenderedToSource, title: "Align Rendered to HTML", shortcutKey: nil),
            LinkedScrollingMenuItem(command: .alignSourceToRendered, title: "Align HTML to Rendered", shortcutKey: nil),
        ]
        let actual = LinkedScrollingUnit.viewMenuItems(sourceName: "HTML")
        #expect(actual == expected, "clause 1.4: expected \(expected), got \(actual)")
    }

    // clear-clause: linked-scrolling#1.4
    @Test("linked-scrolling#1.4: View menu items for a Markdown document, without \"Now\"")
    func viewMenuMarkdown() {
        let actual = LinkedScrollingUnit.viewMenuItems(sourceName: "Markdown")
        #expect(actual.map(\.title) == ["Toggle Linked Scrolling", "Align Rendered to Markdown", "Align Markdown to Rendered"],
                "clause 1.4: got titles \(actual.map(\.title))")
        #expect(actual.map(\.command) == [.toggleLinking, .alignRenderedToSource, .alignSourceToRendered], "clause 1.4: commands out of order: \(actual.map(\.command))")
        #expect(actual.map(\.shortcutKey) == ["l", nil, nil], "clause 1.4: expected ⌥⌘L only on the toggle, got \(actual.map(\.shortcutKey))")
        #expect(actual.allSatisfy { !$0.title.contains("Now") }, "clause 1.4: the View menu titles must not say \"Now\"")
    }

    // clear-clause: linked-scrolling#1.5
    @Test("linked-scrolling#1.5: with no rendered pane the toggle changes the stored setting and the Align items do nothing")
    func noRenderedPane() async {
        let (defaults, name) = DDefaults.makeSuite()
        defer { defaults.removePersistentDomain(forName: name) }
        let source = DFakePane(line: 7)
        let c = LinkedScrollingUnit.makeController(defaults: defaults, now: { ContinuousClock.now }, isPinching: { false })
        c.register(source, as: .source)
        c.perform(.toggleLinking)
        await c.settle()
        #expect(defaults.bool(forKey: "ScrollSyncLinked") && c.isLinked, "clause 1.5: expected linking stored on")
        c.perform(.alignRenderedToSource)
        c.perform(.alignSourceToRendered)
        c.align(to: nil)
        await c.settle()
        #expect(source.scrolls.isEmpty, "clause 1.5: Align items must scroll nothing, got \(source.scrolls)")
        // "a Markdown file opened afterwards starts linked"
        let next = LinkedScrollingUnit.makeController(defaults: defaults, now: { ContinuousClock.now }, isPinching: { false })
        #expect(next.isLinked, "clause 1.5: a controller made afterwards expected to start linked")
    }

    // clear-clause: linked-scrolling#2.1
    @Test("linked-scrolling#2.1: no stored value means unlinked; toggling stores ScrollSyncLinked")
    func linkedStored() async {
        let rig = DLinkRig()
        defer { rig.cleanUp() }
        #expect(!rig.controller.isLinked, "clause 2.1: no stored value expected unlinked")
        #expect(LinkedScrollingDefaults.linkedKey == "ScrollSyncLinked" && LinkedScrollingDefaults.anchorKey == "ScrollSyncAnchor",
                "clause 2.1/2.2: keys expected ScrollSyncLinked/ScrollSyncAnchor, got \(LinkedScrollingDefaults.linkedKey)/\(LinkedScrollingDefaults.anchorKey)")
        rig.controller.toggleLinked()
        await rig.flush()
        #expect(rig.defaults.object(forKey: "ScrollSyncLinked") as? Bool == true, "clause 2.1: expected true under ScrollSyncLinked, got \(String(describing: rig.defaults.object(forKey: "ScrollSyncLinked")))")
        rig.controller.setLinked(false)
        await rig.flush()
        #expect(rig.defaults.object(forKey: "ScrollSyncLinked") as? Bool == false, "clause 2.1: expected false stored after turning it off")
        rig.controller.perform(.toggleLinking)
        await rig.flush()
        #expect(rig.controller.isLinked && rig.defaults.bool(forKey: "ScrollSyncLinked"), "clause 2.1: perform(.toggleLinking) expected linked and stored")
        rig.controller.anchor = .rendered
        #expect(rig.storedKeys.isSubset(of: ["ScrollSyncLinked", "ScrollSyncAnchor"]), "clause 2.1: no other key may be used, got \(rig.storedKeys)")
    }

    // clear-clause: linked-scrolling#2.1
    @Test("linked-scrolling#2.1: a stored true is read when the controller is made")
    func linkedRead() {
        let on = DLinkRig(linked: true)
        defer { on.cleanUp() }
        #expect(on.controller.isLinked, "clause 2.1: stored true expected linked")
        let off = DLinkRig(linked: false)
        defer { off.cleanUp() }
        #expect(!off.controller.isLinked, "clause 2.1: stored false expected unlinked")
    }

    // clear-clause: linked-scrolling#2.2
    @Test("linked-scrolling#2.2: stored anchors are read: rendered, markdown, unknown and missing")
    func anchorRead() {
        let cases: [(String?, ScrollPane)] = [("rendered", .rendered), ("markdown", .source), ("html", .source), ("source", .source), ("", .source), ("Rendered", .source), (nil, .source)]
        for (stored, expected) in cases {
            let rig = DLinkRig(anchor: stored)
            defer { rig.cleanUp() }
            #expect(rig.controller.anchor == expected, "clause 2.2: stored \(String(describing: stored)) expected \(expected), got \(rig.controller.anchor)")
        }
    }

    // clear-clause: linked-scrolling#2.2
    @Test("linked-scrolling#2.2: choosing an anchor stores markdown for the source pane, rendered for the rendered pane")
    func anchorWritten() {
        let rig = DLinkRig()
        defer { rig.cleanUp() }
        rig.controller.anchor = .rendered
        #expect(rig.defaults.string(forKey: "ScrollSyncAnchor") == "rendered", "clause 2.2: expected \"rendered\", got \(String(describing: rig.defaults.string(forKey: "ScrollSyncAnchor")))")
        rig.controller.anchor = .source
        #expect(rig.defaults.string(forKey: "ScrollSyncAnchor") == "markdown", "clause 2.2: expected \"markdown\" (never \"source\"), got \(String(describing: rig.defaults.string(forKey: "ScrollSyncAnchor")))")
        #expect(StoredScrollAnchor(.source) == .markdown && StoredScrollAnchor.markdown.pane == .source && StoredScrollAnchor.rendered.pane == .rendered,
                "clause 2.2: StoredScrollAnchor mapping")
    }

    // clear-clause: linked-scrolling#2.3
    @Test("linked-scrolling#2.3: windows keep their own state once made; later windows read the stored one")
    func windowsIndependent() async {
        let shared = DDefaults.makeSuite()
        defer { shared.0.removePersistentDomain(forName: shared.1) }
        let a = DLinkRig(suite: shared), b = DLinkRig(suite: shared)
        #expect(!a.controller.isLinked && !b.controller.isLinked, "clause 2.3 premise: both unlinked")
        a.controller.setLinked(true)
        a.controller.anchor = .rendered
        await a.flush()
        #expect(a.controller.isLinked, "clause 2.3: window A expected linked")
        #expect(!b.controller.isLinked && b.controller.anchor == .source, "clause 2.3: window B must stay unlinked with the source anchor, got \(b.controller.isLinked) \(b.controller.anchor)")
        let c = DLinkRig(suite: shared)
        #expect(c.controller.isLinked && c.controller.anchor == .rendered, "clause 2.3: window C expected linked with the rendered anchor, got \(c.controller.isLinked) \(c.controller.anchor)")
        // two windows that disagree keep working
        b.source.line = 5
        await b.report(.source, 5, atMs: 0)
        #expect(b.rendered.scrolls.isEmpty, "clause 2.3: the unlinked window B must not follow")
        await a.report(.rendered, 9, atMs: 400)   // after the 300 ms leader window of the alignment at t=0
        #expect(a.source.scrolls == [9], "clause 2.3: the linked window A expected to follow, got \(a.source.scrolls)")
    }

    // Toolbar control (view only; the contract exposes only an AnyView).
    // clear-clause: linked-scrolling#1.1
    @Test("linked-scrolling#1.1: the Link Scrolling toolbar group is shown only for documents with a rendered pane", .disabled("BACKLOG: needs a UI scenario test"))
    func toolbarGroup() {
        // Scenario: a Markdown file's window shows the toggle ("Link Scrolling", arrow.up.and.down.text.horizontal, highlighted
        // while linked) and the options menu (chevron.down, no indicator, help "Choose which pane to align to"); a .py file doesn't.
    }

    // clear-clause: linked-scrolling#1.2
    @Test("linked-scrolling#1.2: the toggle's help tag for linked and unlinked", .disabled("BACKLOG: needs a UI scenario test"))
    func toggleHelpTags() {
        // Scenario: linked -> "Scrolling is linked (⌥⌘L). Click to scroll the panes independently."; unlinked, HTML page, anchor
        // rendered -> "Scrolling is independent (⌥⌘L). Click to link and align to the Rendered pane."; never the linked text unlinked.
    }

    // clear-clause: linked-scrolling#1.3
    @Test("linked-scrolling#1.3: the options menu items", .disabled("BACKLOG: needs a UI scenario test"))
    func optionsMenu() {
        // Scenario: Markdown document -> "When Linking, Align To": "Markdown Pane" / "Rendered Pane" (current anchor checked), divider,
        // "Align Rendered to Markdown Now", "Align Markdown to Rendered Now"; an HTML page never says "Markdown".
    }
}
