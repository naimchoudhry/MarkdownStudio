// linked-scrolling#1.5, 2.4, 2.5, 3.1: the linked setting is one for the whole app (controllers made from the same
// user defaults); the anchor stays per window. Replaces the evidence of the tombstoned 2.3.
import Foundation
import Observation
import Testing
import LinkedScrolling
import LinkedScrollingContract

/// A window with no rendered pane (a `.txt` file): only a source pane registers.
private func makeTextWindow(_ defaults: UserDefaults) -> (controller: any LinkedScrollingControlling, source: DFakePane) {
    let source = DFakePane(line: 7)
    let controller = LinkedScrollingUnit.makeController(defaults: defaults, now: { ContinuousClock.now }, isPinching: { false })
    controller.register(source, as: .source)
    return (controller, source)
}

private func observed(read: () -> Void, change: () -> Void) -> Bool {
    final class Flag: @unchecked Sendable { nonisolated(unsafe) var fired = false }
    let flag = Flag()
    withObservationTracking { read() } onChange: { flag.fired = true }
    change()
    return flag.fired
}

@Suite("linked-scrolling app-wide setting")
struct DLinkedScrollingAppWideTests {
    // MARK: 2.4 one linked setting for the whole app

    // clear-clause: linked-scrolling#2.4
    @Test("linked-scrolling#2.4: windows A and B unlinked; link A and B is linked too; a new window C opens linked")
    func linkOneLinksAll() {
        let shared = DDefaults.makeSuite()
        defer { shared.0.removePersistentDomain(forName: shared.1) }
        let a = DLinkRig(suite: shared), b = DLinkRig(suite: shared)
        #expect(!a.controller.isLinked && !b.controller.isLinked, "clause 2.4 premise: both unlinked")
        a.controller.perform(.toggleLinking)
        #expect(a.controller.isLinked && b.controller.isLinked, "clause 2.4: expected A and B linked at once, got A \(a.controller.isLinked) B \(b.controller.isLinked)")
        let c = DLinkRig(suite: shared)
        #expect(c.controller.isLinked, "clause 2.4: a window opened later expected to start linked")
    }

    // clear-clause: linked-scrolling#2.4
    @Test("linked-scrolling#2.4: A, B and C linked; ⌥⌘L in B unlinks all three and stores false")
    func toggleOffUnlinksAll() {
        let shared = DDefaults.makeSuite()
        defer { shared.0.removePersistentDomain(forName: shared.1) }
        let a = DLinkRig(linked: true, suite: shared), b = DLinkRig(suite: shared), c = DLinkRig(suite: shared)
        #expect(a.controller.isLinked && b.controller.isLinked && c.controller.isLinked, "clause 2.4 premise: all three linked")
        b.controller.perform(.toggleLinking)
        #expect(!a.controller.isLinked && !b.controller.isLinked && !c.controller.isLinked,
                "clause 2.4: expected all unlinked, got A \(a.controller.isLinked) B \(b.controller.isLinked) C \(c.controller.isLinked)")
        #expect(shared.0.object(forKey: "ScrollSyncLinked") as? Bool == false, "clause 2.4: expected false stored under ScrollSyncLinked, got \(String(describing: shared.0.object(forKey: "ScrollSyncLinked")))")
        #expect(!DLinkRig(suite: shared).controller.isLinked, "clause 2.4: a new window expected unlinked")
    }

    // clear-clause: linked-scrolling#2.4
    @Test("linked-scrolling#2.4: A.setLinked(true) makes B.isLinked true as soon as it returns; B.toggleLinked() makes A.isLinked false")
    func updatedBeforeReturn() {
        let shared = DDefaults.makeSuite()
        defer { shared.0.removePersistentDomain(forName: shared.1) }
        let a = DLinkRig(suite: shared), b = DLinkRig(suite: shared)
        a.controller.setLinked(true)
        #expect(b.controller.isLinked, "clause 2.4: expected B linked as soon as A.setLinked(true) returned")
        b.controller.toggleLinked()
        #expect(!a.controller.isLinked, "clause 2.4: expected A unlinked as soon as B.toggleLinked() returned, got \(a.controller.isLinked)")
        a.controller.setLinked(false)
        #expect(!b.controller.isLinked, "clause 2.4: setLinked(false) on an unlinked setting expected to leave B unlinked")
        b.controller.setLinked(true)
        #expect(a.controller.isLinked, "clause 2.4: expected A linked as soon as B.setLinked(true) returned")
    }

    // clear-clause: linked-scrolling#2.4
    @Test("linked-scrolling#2.4: another window's change is observable on isLinked, so the toolbar control shows it")
    func otherWindowChangeObservable() {
        let shared = DDefaults.makeSuite()
        defer { shared.0.removePersistentDomain(forName: shared.1) }
        let a = DLinkRig(suite: shared), b = DLinkRig(suite: shared)
        #expect(observed(read: { _ = b.controller.isLinked }, change: { a.controller.setLinked(true) }),
                "clause 2.4: an observer of B.isLinked expected to be notified when A turns linking on")
        #expect(observed(read: { _ = a.controller.isLinked }, change: { b.controller.setLinked(false) }),
                "clause 2.4: an observer of A.isLinked expected to be notified when B turns linking off")
    }

    // clear-clause: linked-scrolling#2.4
    @Test("linked-scrolling#2.4: ⌥⌘L in a .txt window (no rendered pane) links the Markdown window behind it, which aligns once")
    func textWindowTogglesMarkdownWindow() async {
        let shared = DDefaults.makeSuite()
        defer { shared.0.removePersistentDomain(forName: shared.1) }
        let markdown = DLinkRig(suite: shared)
        markdown.source.line = 25; markdown.rendered.line = 2
        let text = makeTextWindow(shared.0)
        text.controller.perform(.toggleLinking)
        #expect(markdown.controller.isLinked && text.controller.isLinked, "clause 2.4/1.5: expected both windows linked, got Markdown \(markdown.controller.isLinked) text \(text.controller.isLinked)")
        await markdown.flush()
        await text.controller.settle()
        #expect(markdown.rendered.scrolls == [25], "clause 3.1: expected the Markdown window to align once to 25, got \(markdown.rendered.scrolls)")
        #expect(text.source.scrolls.isEmpty, "clause 1.5: nothing may scroll in the .txt window, got \(text.source.scrolls)")
    }

    // clear-clause: linked-scrolling#2.4
    @Test("linked-scrolling#2.4: link, close window A, then unlink in B: no failure; B and new windows are unlinked; the closed controller is not kept alive")
    func closedWindowNotKeptAlive() async {
        let shared = DDefaults.makeSuite()
        defer { shared.0.removePersistentDomain(forName: shared.1) }
        let b = DLinkRig(suite: shared)
        weak var weakA: AnyObject?
        do {
            let a = DLinkRig(suite: shared)
            weakA = a.controller as AnyObject
            a.controller.setLinked(true)
            await a.flush()
            #expect(b.controller.isLinked, "clause 2.4 premise: B linked by A")
        }
        await b.flush()
        #expect(weakA == nil, "clause 2.4: a closed window's controller must not be kept alive by the shared setting")
        b.controller.setLinked(false)
        await b.flush()
        #expect(!b.controller.isLinked, "clause 2.4: expected B unlinked")
        #expect(shared.0.object(forKey: "ScrollSyncLinked") as? Bool == false, "clause 2.4: expected false stored")
        #expect(!DLinkRig(suite: shared).controller.isLinked, "clause 2.4: a new window expected unlinked")
    }

    // clear-clause: linked-scrolling#2.4
    @Test("linked-scrolling#2.4: link, quit and relaunch: every window opens linked")
    func rememberedAcrossLaunches() async {
        let shared = DDefaults.makeSuite()
        defer { shared.0.removePersistentDomain(forName: shared.1) }
        do {
            let first = DLinkRig(suite: shared)
            first.controller.setLinked(true)
            await first.flush()
        }
        #expect(shared.0.object(forKey: "ScrollSyncLinked") as? Bool == true, "clause 2.4/2.1: expected true stored")
        let windows = (0..<3).map { _ in DLinkRig(suite: shared) }
        #expect(windows.allSatisfy { $0.controller.isLinked }, "clause 2.4: expected every window linked after a relaunch, got \(windows.map(\.controller.isLinked))")
    }

    // clear-clause: linked-scrolling#2.4
    @Test("linked-scrolling#2.4: controllers made from different user defaults don't share the setting")
    func differentDefaultsIndependent() {
        let one = DLinkRig(), two = DLinkRig()
        defer { one.cleanUp(); two.cleanUp() }
        one.controller.setLinked(true)
        #expect(one.controller.isLinked && !two.controller.isLinked, "clause 2.4: only controllers from the same defaults share; got one \(one.controller.isLinked) two \(two.controller.isLinked)")
    }

    // clear-clause: linked-scrolling#2.4
    @Test("linked-scrolling#2.4: property: after any sequence of toggles, sets, opens and closes, every open controller agrees with the stored setting")
    func sharedSettingProperty() async {
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        for run in 0..<100 {
            let shared = DDefaults.makeSuite()
            var windows: [DLinkRig] = [DLinkRig(suite: shared)]
            var log: [String] = []
            for _ in 0..<25 {
                switch g.int(0...5) {
                case 0:
                    windows.append(DLinkRig(suite: shared)); log.append("open")
                case 1 where windows.count > 1:
                    windows.remove(at: g.int(0...(windows.count - 1))); log.append("close")
                case 2:
                    let on = g.bool(); windows[g.int(0...(windows.count - 1))].controller.setLinked(on); log.append("set \(on)")
                default:
                    windows[g.int(0...(windows.count - 1))].controller.toggleLinked(); log.append("toggle")
                }
                let stored = shared.0.bool(forKey: "ScrollSyncLinked")
                let states = windows.map(\.controller.isLinked)
                #expect(states.allSatisfy { $0 == stored }, "clause 2.4 (seed \(seed), run \(run)): after \(log) expected every window \(stored), got \(states)")
            }
            for w in windows { await w.flush() }
            shared.0.removePersistentDomain(forName: shared.1)
        }
    }

    // MARK: 2.5 the anchor stays per window

    // clear-clause: linked-scrolling#2.5
    @Test("linked-scrolling#2.5: choosing \"Rendered Pane\" in A leaves B on the source pane; a new window C opens on the rendered pane")
    func anchorPerWindow() async {
        let shared = DDefaults.makeSuite()
        defer { shared.0.removePersistentDomain(forName: shared.1) }
        let a = DLinkRig(suite: shared), b = DLinkRig(suite: shared)
        #expect(a.controller.anchor == .source && b.controller.anchor == .source, "clause 2.5 premise: both anchored to the source pane")
        a.controller.anchor = .rendered
        #expect(a.controller.anchor == .rendered, "clause 2.5: expected A anchored to the rendered pane")
        #expect(b.controller.anchor == .source, "clause 2.5: B must stay anchored to the source pane, got \(b.controller.anchor)")
        #expect(shared.0.string(forKey: "ScrollSyncAnchor") == "rendered", "clause 2.2/2.5: expected \"rendered\" stored for later windows")
        let c = DLinkRig(suite: shared)
        #expect(c.controller.anchor == .rendered, "clause 2.5: a new window expected anchored to the rendered pane, got \(c.controller.anchor)")
        #expect(b.controller.anchor == .source, "clause 2.5: B still expected on the source pane")
    }

    // clear-clause: linked-scrolling#2.5
    @Test("linked-scrolling#2.5: windows with different anchors keep working: linked, each follows and a scroll in one is followed in the same window")
    func disagreeingAnchorsWork() async {
        let shared = DDefaults.makeSuite()
        defer { shared.0.removePersistentDomain(forName: shared.1) }
        let a = DLinkRig(suite: shared), b = DLinkRig(suite: shared)
        b.controller.anchor = .rendered
        a.controller.setLinked(true)
        await a.flush(); await b.flush()
        await a.report(.source, 12, atMs: 400)
        await b.report(.rendered, 30, atMs: 400)
        #expect(a.rendered.scrolls.last == 12, "clause 2.5/4.1: A expected its rendered pane to follow to 12, got \(a.rendered.scrolls)")
        #expect(b.source.scrolls.last == 30, "clause 2.5/4.1: B expected its source pane to follow to 30, got \(b.source.scrolls)")
        #expect(a.controller.anchor == .source && b.controller.anchor == .rendered, "clause 2.5: anchors expected unchanged, got \(a.controller.anchor) \(b.controller.anchor)")
    }

    // MARK: 3.1 aligning in every window that becomes linked

    // clear-clause: linked-scrolling#3.1
    @Test("linked-scrolling#3.1: link in A: A's rendered pane scrolls to 40 and B (anchor rendered) has its source pane scrolled to 90")
    func everyWindowAlignsToItsOwnAnchor() async {
        let shared = DDefaults.makeSuite()
        defer { shared.0.removePersistentDomain(forName: shared.1) }
        let a = DLinkRig(suite: shared), b = DLinkRig(suite: shared)
        b.controller.anchor = .rendered
        a.source.line = 40; a.rendered.line = 3
        b.rendered.line = 90; b.source.line = 0
        a.controller.setLinked(true)
        await b.controller.settle()
        await a.controller.settle()
        for _ in 0..<5 { await Task.yield() }
        #expect(a.rendered.scrolls == [40] && a.source.scrolls.isEmpty, "clause 3.1: A expected its rendered pane at 40, got rendered \(a.rendered.scrolls) source \(a.source.scrolls)")
        #expect(b.source.scrolls == [90] && b.rendered.scrolls.isEmpty, "clause 3.1: B expected its source pane at 90, got source \(b.source.scrolls) rendered \(b.rendered.scrolls)")
    }

    // clear-clause: linked-scrolling#3.1
    @Test("linked-scrolling#3.1: settle() on a controller waits for that controller's alignment when another window linked")
    func settleWaitsForOwnAlignment() async {
        let shared = DDefaults.makeSuite()
        defer { shared.0.removePersistentDomain(forName: shared.1) }
        let a = DLinkRig(suite: shared), b = DLinkRig(suite: shared)
        b.source.line = 55; b.rendered.line = 1
        a.controller.setLinked(true)
        await b.controller.settle()
        #expect(b.rendered.scrolls == [55], "clause 3.1: after B.settle() expected B's rendered pane aligned to 55, got \(b.rendered.scrolls)")
    }

    // clear-clause: linked-scrolling#3.1
    @Test("linked-scrolling#3.1: A and B linked; ⌥⌘L in A unlinks both without aligning; again links both, and each aligns once, when linked again")
    func toggleOffThenOnAlignsOnlyOnLinking() async {
        let shared = DDefaults.makeSuite()
        defer { shared.0.removePersistentDomain(forName: shared.1) }
        let a = DLinkRig(linked: true, suite: shared), b = DLinkRig(suite: shared)
        a.source.line = 40; a.rendered.line = 3
        b.source.line = 70; b.rendered.line = 5
        a.controller.perform(.toggleLinking)
        await a.flush(); await b.flush()
        #expect(!a.controller.isLinked && !b.controller.isLinked, "clause 3.1 premise: both unlinked")
        #expect(a.source.scrolls.isEmpty && a.rendered.scrolls.isEmpty && b.source.scrolls.isEmpty && b.rendered.scrolls.isEmpty,
                "clause 3.1: turning linking off expected no alignment, got A \(a.source.scrolls)/\(a.rendered.scrolls) B \(b.source.scrolls)/\(b.rendered.scrolls)")
        a.controller.perform(.toggleLinking)
        await a.flush(); await b.flush()
        #expect(a.controller.isLinked && b.controller.isLinked, "clause 3.1 premise: both linked again")
        #expect(a.rendered.scrolls == [40] && a.source.scrolls.isEmpty, "clause 3.1: A expected one alignment to 40, got \(a.rendered.scrolls) / \(a.source.scrolls)")
        #expect(b.rendered.scrolls == [70] && b.source.scrolls.isEmpty, "clause 3.1: B expected one alignment to 70, got \(b.rendered.scrolls) / \(b.source.scrolls)")
    }

    // clear-clause: linked-scrolling#3.1
    @Test("linked-scrolling#3.1: a window already linked doesn't align again when another window sets linking on")
    func alreadyLinkedWindowDoesNotAlign() async {
        let shared = DDefaults.makeSuite()
        defer { shared.0.removePersistentDomain(forName: shared.1) }
        let a = DLinkRig(linked: true, suite: shared), b = DLinkRig(suite: shared)
        a.source.line = 40; b.source.line = 60
        b.controller.setLinked(true)
        await a.flush(); await b.flush()
        #expect(a.rendered.scrolls.isEmpty && a.source.scrolls.isEmpty, "clause 3.1: A was already linked, expected no alignment, got \(a.rendered.scrolls) / \(a.source.scrolls)")
        #expect(b.rendered.scrolls.isEmpty && b.source.scrolls.isEmpty, "clause 3.1: the setting was already on, expected no alignment in B, got \(b.rendered.scrolls) / \(b.source.scrolls)")
    }

    // MARK: 1.5 the View menu without a rendered pane

    // clear-clause: linked-scrolling#1.5
    @Test("linked-scrolling#1.5: a .txt window in front, ⌥⌘L: nothing scrolls there, and the open unlinked Markdown window links and aligns once")
    func textWindowInFrontLinksOpenWindows() async {
        let shared = DDefaults.makeSuite()
        defer { shared.0.removePersistentDomain(forName: shared.1) }
        let markdown = DLinkRig(suite: shared)
        markdown.source.line = 18; markdown.rendered.line = 0
        let text = makeTextWindow(shared.0)
        text.controller.perform(.toggleLinking)
        text.controller.perform(.alignRenderedToSource)
        text.controller.perform(.alignSourceToRendered)
        text.controller.align(to: nil)
        await text.controller.settle()
        await markdown.flush()
        #expect(text.source.scrolls.isEmpty, "clause 1.5: nothing may scroll in the window in front, got \(text.source.scrolls)")
        #expect(markdown.controller.isLinked, "clause 1.5: expected the Markdown window linked")
        #expect(markdown.rendered.scrolls == [18], "clause 1.5/3.1: expected the Markdown window aligned once to 18, got \(markdown.rendered.scrolls)")
        let later = DLinkRig(suite: shared)
        #expect(later.controller.isLinked, "clause 1.5: a Markdown file opened afterwards expected to start linked")
    }
}
