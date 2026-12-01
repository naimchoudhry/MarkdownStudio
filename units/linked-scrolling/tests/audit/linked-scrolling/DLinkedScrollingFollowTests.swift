// linked-scrolling#3.1-3.3, 4.1-4.4, 5.1, 6.1: aligning, following, leader windows (controller, fake panes, injected clock).
import Foundation
import Testing
import LinkedScrolling
import LinkedScrollingContract

@Suite("linked-scrolling controller")
struct DLinkedScrollingFollowTests {
    // MARK: 3 aligning

    // clear-clause: linked-scrolling#3.1
    @Test("linked-scrolling#3.1: turning linking on aligns the other pane to the anchor (source anchor)")
    func linkOnSourceAnchor() async {
        let rig = DLinkRig(anchor: "markdown")
        defer { rig.cleanUp() }
        rig.source.line = 40; rig.rendered.line = 3
        rig.controller.setLinked(true)
        await rig.flush()
        #expect(rig.rendered.scrolls == [40] && rig.source.scrolls.isEmpty, "clause 3.1: expected the rendered pane scrolled to 40, got \(rig.rendered.scrolls) / source \(rig.source.scrolls)")
    }

    // clear-clause: linked-scrolling#3.1
    @Test("linked-scrolling#3.1: with the rendered anchor the source pane is scrolled")
    func linkOnRenderedAnchor() async {
        let rig = DLinkRig(anchor: "rendered")
        defer { rig.cleanUp() }
        rig.source.line = 40; rig.rendered.line = 12.5
        rig.controller.toggleLinked()
        await rig.flush()
        #expect(rig.source.scrolls == [12.5] && rig.rendered.scrolls.isEmpty, "clause 3.1: expected the source pane scrolled to 12.5, got \(rig.source.scrolls) / rendered \(rig.rendered.scrolls)")
    }

    // clear-clause: linked-scrolling#3.1
    @Test("linked-scrolling#3.1: no alignment when turning linking off or when it was already on")
    func noAlignOffOrRepeated() async {
        let rig = DLinkRig(linked: true)
        defer { rig.cleanUp() }
        rig.source.line = 40
        rig.controller.setLinked(true)
        await rig.flush()
        #expect(rig.rendered.scrolls.isEmpty, "clause 3.1: already linked, expected no alignment, got \(rig.rendered.scrolls)")
        rig.controller.setLinked(false)
        await rig.flush()
        #expect(rig.rendered.scrolls.isEmpty && rig.source.scrolls.isEmpty, "clause 3.1: turning off expected no alignment, got \(rig.rendered.scrolls) \(rig.source.scrolls)")
        rig.controller.setLinked(true)
        await rig.flush()
        #expect(rig.rendered.scrolls == [40], "clause 3.1: turning on again expected one alignment to 40, got \(rig.rendered.scrolls)")
    }

    // clear-clause: linked-scrolling#3.2
    @Test("linked-scrolling#3.2: choosing the anchor stores it without scrolling")
    func anchorNoScroll() async {
        let rig = DLinkRig(linked: true)
        defer { rig.cleanUp() }
        rig.source.line = 20; rig.rendered.line = 90
        rig.controller.anchor = .rendered
        await rig.flush()
        rig.controller.anchor = .source
        await rig.flush()
        #expect(rig.source.scrolls.isEmpty && rig.rendered.scrolls.isEmpty, "clause 3.2: expected nothing to scroll, got \(rig.source.scrolls) \(rig.rendered.scrolls)")
    }

    // clear-clause: linked-scrolling#3.3
    @Test("linked-scrolling#3.3: align to the rendered pane scrolls the source pane once, even when unlinked")
    func alignExample() async {
        let rig = DLinkRig()
        defer { rig.cleanUp() }
        rig.rendered.line = 120.5
        rig.controller.perform(.alignSourceToRendered)
        await rig.flush()
        #expect(rig.source.scrolls == [120.5], "clause 3.3: expected the source pane scrolled to 120.5, got \(rig.source.scrolls)")
        #expect(!rig.controller.isLinked && rig.rendered.scrolls.isEmpty, "clause 3.3: linking stays off and the rendered pane stays put")
    }

    // clear-clause: linked-scrolling#3.3
    @Test("linked-scrolling#3.3: align rendered to source, and align(to: nil) uses the anchor")
    func alignOtherDirectionAndAnchor() async {
        let rig = DLinkRig(anchor: "rendered")
        defer { rig.cleanUp() }
        rig.source.line = 33; rig.rendered.line = 8
        rig.controller.perform(.alignRenderedToSource)
        await rig.flush()
        #expect(rig.rendered.scrolls == [33], "clause 3.3: expected the rendered pane at 33, got \(rig.rendered.scrolls)")
        rig.controller.align(to: nil)
        await rig.flush()
        #expect(rig.source.scrolls == [33], "clause 3.3: align(to: nil) with the rendered anchor expected the source pane scrolled to the rendered pane's 33, got \(rig.source.scrolls)")
    }

    // clear-clause: linked-scrolling#3.3
    @Test("linked-scrolling#3.3: nothing happens unless both panes exist")
    func alignNeedsBothPanes() async {
        let (defaults, name) = DDefaults.makeSuite()
        defer { defaults.removePersistentDomain(forName: name) }
        let c = LinkedScrollingUnit.makeController(defaults: defaults, now: { ContinuousClock.now }, isPinching: { false })
        let none = DFakePane()
        c.perform(.alignSourceToRendered)
        c.perform(.alignRenderedToSource)
        c.setLinked(true)
        await c.settle()
        let rendered = DFakePane(line: 5)
        c.register(rendered, as: .rendered)
        c.perform(.alignSourceToRendered)
        c.perform(.alignRenderedToSource)
        c.align(to: .rendered)
        await c.settle()
        #expect(rendered.scrolls.isEmpty && none.scrolls.isEmpty, "clause 3.3: with only one pane nothing may scroll, got \(rendered.scrolls)")
    }

    // clear-clause: linked-scrolling#3.3, linked-scrolling#4.2
    @Test("linked-scrolling#3.3: the chosen pane leads for 300 ms, so the follower's echo is ignored")
    func alignLeaderWindow() async {
        let rig = DLinkRig(linked: true)
        defer { rig.cleanUp() }
        rig.rendered.line = 60
        rig.clock.at(ms: 0)
        rig.controller.align(to: .rendered)
        await rig.flush()
        #expect(rig.source.scrolls == [60], "clause 3.3 premise: source aligned to 60, got \(rig.source.scrolls)")
        await rig.report(.source, 60, atMs: 100)
        #expect(rig.rendered.scrolls.isEmpty, "clause 3.3: the echo at 100 ms must not scroll the leader back, got \(rig.rendered.scrolls)")
        await rig.report(.source, 61, atMs: 301)
        #expect(rig.rendered.scrolls == [61], "clause 3.3: after 300 ms the source pane is followed again, got \(rig.rendered.scrolls)")
    }

    // clear-clause: linked-scrolling#3.3, linked-scrolling#4.4
    @Test("linked-scrolling#3.3: a longer hold already in place for the chosen pane is kept")
    func alignKeepsLongerHold() async {
        let rig = DLinkRig(linked: true)
        defer { rig.cleanUp() }
        rig.clock.at(ms: 0)
        rig.controller.hold(leader: .rendered, for: .milliseconds(1000))
        rig.clock.at(ms: 100)
        rig.controller.align(to: .rendered)
        await rig.flush()
        await rig.report(.source, 3, atMs: 900)
        #expect(rig.rendered.scrolls.isEmpty, "clause 3.3: the 1000 ms hold must stay, report at 900 ms expected ignored, got \(rig.rendered.scrolls)")
        await rig.report(.source, 4, atMs: 1001)
        #expect(rig.rendered.scrolls == [4], "clause 3.3: expected following after the hold, got \(rig.rendered.scrolls)")
    }

    // MARK: 4 following

    // clear-clause: linked-scrolling#4.1
    @Test("linked-scrolling#4.1: while linked a scroll in one pane scrolls the other to the same line")
    func followExample() async {
        let rig = DLinkRig(linked: true)
        defer { rig.cleanUp() }
        await rig.report(.source, 57.25, atMs: 0)
        #expect(rig.rendered.scrolls == [57.25], "clause 4.1: expected the rendered pane asked for 57.25, got \(rig.rendered.scrolls)")
        await rig.report(.rendered, 12.5, atMs: 1000)
        #expect(rig.source.scrolls == [12.5], "clause 4.1: expected the source pane asked for 12.5, got \(rig.source.scrolls)")
    }

    // clear-clause: linked-scrolling#4.1
    @Test("linked-scrolling#4.1: while unlinked nothing follows")
    func noFollowUnlinked() async {
        let rig = DLinkRig(linked: false)
        defer { rig.cleanUp() }
        await rig.report(.source, 10, atMs: 0)
        await rig.report(.rendered, 20, atMs: 1000)
        #expect(rig.source.scrolls.isEmpty && rig.rendered.scrolls.isEmpty, "clause 4.1: expected no scrolling while unlinked, got \(rig.source.scrolls) \(rig.rendered.scrolls)")
    }

    // clear-clause: linked-scrolling#4.2
    @Test("linked-scrolling#4.2: the example sequence of leader windows")
    func leaderExample() async {
        let rig = DLinkRig(linked: true)
        defer { rig.cleanUp() }
        await rig.report(.source, 10, atMs: 0)
        #expect(rig.rendered.scrolls == [10], "clause 4.2: t=0 source report expected followed, got \(rig.rendered.scrolls)")
        await rig.report(.rendered, 50, atMs: 120)
        #expect(rig.source.scrolls.isEmpty, "clause 4.2: t=120 rendered report expected ignored, got \(rig.source.scrolls)")
        await rig.report(.source, 11, atMs: 200)
        #expect(rig.rendered.scrolls == [10, 11], "clause 4.2: t=200 source report expected followed, got \(rig.rendered.scrolls)")
        await rig.report(.rendered, 55, atMs: 499)
        #expect(rig.source.scrolls.isEmpty, "clause 4.2: the window now ends at 500 ms, t=499 rendered report expected ignored, got \(rig.source.scrolls)")
        await rig.report(.rendered, 60, atMs: 520)
        #expect(rig.source.scrolls == [60], "clause 4.2: t=520 rendered report expected followed, got \(rig.source.scrolls)")
        await rig.report(.source, 12, atMs: 700)
        #expect(rig.rendered.scrolls == [10, 11], "clause 4.2: the rendered pane now leads until 820 ms, t=700 expected ignored, got \(rig.rendered.scrolls)")
        await rig.report(.source, 13, atMs: 821)
        #expect(rig.rendered.scrolls == [10, 11, 13], "clause 4.2: t=821 expected followed, got \(rig.rendered.scrolls)")
    }

    // clear-clause: linked-scrolling#4.2
    @Test("linked-scrolling#4.2: the same pane scrolling again is always followed")
    func samePaneFollowed() async {
        let rig = DLinkRig(linked: true)
        defer { rig.cleanUp() }
        for (i, t) in [0, 10, 20, 30, 40].enumerated() { await rig.report(.source, Double(i), atMs: t) }
        #expect(rig.rendered.scrolls == [0, 1, 2, 3, 4], "clause 4.2: expected every report followed, got \(rig.rendered.scrolls)")
    }

    // clear-clause: linked-scrolling#4.2, linked-scrolling#4.4
    @Test("linked-scrolling#4.2: property, 120 random event sequences agree with the leader model")
    func leaderProperty() async {
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        for run in 0..<120 {
            let rig = DLinkRig(linked: true)
            var model = DLeaderModel()
            var t = 0
            var log: [String] = []
            for _ in 0..<30 {
                t += 7 * g.int(0...60)                       // multiples of 7 ms never hit a window edge exactly
                rig.clock.at(ms: t)
                let pane: ScrollPane = g.bool() ? .source : .rendered
                if g.int(0...5) == 0 {
                    let ms = g.pick([500, 1000, 7 * 20])
                    rig.controller.hold(leader: pane, for: .milliseconds(ms))
                    model.hold(pane, ms: ms, at: t)
                    log.append("t\(t) hold \(pane) \(ms)")
                } else {
                    let line = Double(g.int(0...400)) / 4
                    rig.controller.pane(pane, didScrollTo: line)
                    model.report(pane, line, at: t)
                    log.append("t\(t) \(pane) \(line)")
                }
            }
            await rig.flush()
            #expect(rig.source.scrolls == model.scrolled(.source) && rig.rendered.scrolls == model.scrolled(.rendered),
                    "clause 4.2/4.4 (seed \(seed), run \(run)): events \(log); expected source \(model.scrolled(.source)) rendered \(model.scrolled(.rendered)), got \(rig.source.scrolls) \(rig.rendered.scrolls)")
            rig.cleanUp()
        }
    }

    // clear-clause: linked-scrolling#4.3
    @Test("linked-scrolling#4.3: scroll reports during a pinch are ignored and do not change the leader")
    func pinchIgnored() async {
        let rig = DLinkRig(linked: true)
        defer { rig.cleanUp() }
        rig.pinching.value = true
        await rig.report(.source, 10, atMs: 0)
        await rig.report(.rendered, 20, atMs: 500)
        #expect(rig.source.scrolls.isEmpty && rig.rendered.scrolls.isEmpty, "clause 4.3: nothing may scroll during a pinch, got \(rig.source.scrolls) \(rig.rendered.scrolls)")
        rig.pinching.value = false
        await rig.report(.source, 30, atMs: 510)
        #expect(rig.rendered.scrolls == [30], "clause 4.3: the pinch reports must not have made a pane leader, expected the source report at 510 ms followed, got \(rig.rendered.scrolls)")
    }

    // clear-clause: linked-scrolling#4.4
    @Test("linked-scrolling#4.4: a hold does not shorten a longer one for the same pane, and a different pane's hold takes over")
    func holdExamples() async {
        let a = DLinkRig(linked: true)
        defer { a.cleanUp() }
        a.clock.at(ms: 0)
        a.controller.hold(leader: .rendered, for: .milliseconds(1000))
        a.clock.at(ms: 100)
        a.controller.hold(leader: .rendered, for: .milliseconds(500))
        await a.report(.source, 1, atMs: 999 - 999 % 7)         // 994 ms, still inside the 1000 ms hold
        #expect(a.rendered.scrolls.isEmpty, "clause 4.4: rendered leads until 1000 ms, a source report at 994 ms expected ignored, got \(a.rendered.scrolls)")
        await a.report(.source, 2, atMs: 1001)
        #expect(a.rendered.scrolls == [2], "clause 4.4: expected the source followed after 1000 ms, got \(a.rendered.scrolls)")

        let b = DLinkRig(linked: true)
        defer { b.cleanUp() }
        b.clock.at(ms: 0)
        b.controller.hold(leader: .rendered, for: .milliseconds(1000))
        b.clock.at(ms: 100)
        b.controller.hold(leader: .source, for: .milliseconds(500))
        await b.report(.rendered, 7, atMs: 550)
        #expect(b.source.scrolls.isEmpty, "clause 4.4: source leads until 600 ms, a rendered report at 550 ms expected ignored, got \(b.source.scrolls)")
        await b.report(.rendered, 8, atMs: 601)
        #expect(b.source.scrolls == [8], "clause 4.4: expected the rendered report at 601 ms followed, got \(b.source.scrolls)")
    }

    // MARK: 5 and 6

    // clear-clause: linked-scrolling#5.1
    @Test("linked-scrolling#5.1: a source pane registering while the rendered pane exists makes the rendered pane lead for 1 s")
    func reshownSource() async {
        let rig = DLinkRig(linked: true, register: false)
        defer { rig.cleanUp() }
        rig.controller.register(rig.rendered, as: .rendered)
        rig.clock.at(ms: 0)
        rig.controller.register(rig.source, as: .source)
        await rig.report(.source, 0, atMs: 100)
        #expect(rig.rendered.scrolls.isEmpty, "clause 5.1: the new source pane at the top must not scroll the rendered pane, got \(rig.rendered.scrolls)")
        await rig.report(.source, 2, atMs: 994)
        #expect(rig.rendered.scrolls.isEmpty, "clause 5.1: still inside 1 s, expected ignored, got \(rig.rendered.scrolls)")
        await rig.report(.source, 3, atMs: 1001)
        #expect(rig.rendered.scrolls == [3], "clause 5.1: after 1 s expected followed, got \(rig.rendered.scrolls)")
    }

    // clear-clause: linked-scrolling#5.1
    @Test("linked-scrolling#5.1: registering the source pane first, then the rendered pane, holds nothing")
    func firstRegistrationNoHold() async {
        let rig = DLinkRig(linked: true)    // source registers first
        defer { rig.cleanUp() }
        await rig.report(.source, 5, atMs: 0)
        #expect(rig.rendered.scrolls == [5], "clause 5.1: expected the first source report followed, got \(rig.rendered.scrolls)")
    }

    // clear-clause: linked-scrolling#5.2
    @Test("linked-scrolling#5.2: the re-shown source pane is aligned to the rendered pane", .disabled("BACKLOG: needs a UI scenario test"))
    func reshownAligned() {
        // Scenario: unlinked, rendered pane at line 80, hide and show the Markdown pane (⌃⌘M twice) -> after about 150 ms and
        // again about 550 ms the Markdown pane shows line 80 (Document_Window calls align(to: .rendered) with the new source pane).
    }

    // clear-clause: linked-scrolling#6.1
    @Test("linked-scrolling#6.1: while linked, a re-render aligns the rendered pane to the source pane")
    func rerenderAligns() async {
        let rig = DLinkRig(linked: true)
        defer { rig.cleanUp() }
        rig.source.line = 200; rig.rendered.line = 0
        rig.controller.renderedPaneDidReload()
        await rig.flush()
        #expect(rig.rendered.scrolls == [200], "clause 6.1: expected the rendered pane aligned to 200, got \(rig.rendered.scrolls)")
        #expect(rig.source.scrolls.isEmpty, "clause 6.1: the source pane must not move, got \(rig.source.scrolls)")
    }

    // clear-clause: linked-scrolling#6.1
    @Test("linked-scrolling#6.1: no alignment while unlinked")
    func rerenderUnlinked() async {
        let rig = DLinkRig(linked: false)
        defer { rig.cleanUp() }
        rig.source.line = 200
        rig.controller.renderedPaneDidReload()
        await rig.flush()
        #expect(rig.rendered.scrolls.isEmpty, "clause 6.1: expected no alignment while unlinked, got \(rig.rendered.scrolls)")
    }

    // clear-clause: linked-scrolling#6.1
    @Test("linked-scrolling#6.1: not while the rendered pane leads, but again once its time has ended")
    func rerenderRespectsLeader() async {
        let rig = DLinkRig(linked: true)
        defer { rig.cleanUp() }
        rig.source.line = 200
        rig.clock.at(ms: 0)
        rig.controller.hold(leader: .rendered, for: .milliseconds(500))
        rig.clock.at(ms: 100)
        rig.controller.renderedPaneDidReload()
        await rig.flush()
        #expect(rig.rendered.scrolls.isEmpty, "clause 6.1: the rendered pane leads until 500 ms, expected no alignment at 100 ms, got \(rig.rendered.scrolls)")
        rig.clock.at(ms: 501)
        rig.controller.renderedPaneDidReload()
        await rig.flush()
        #expect(rig.rendered.scrolls == [200], "clause 6.1: expected alignment after the hold ended, got \(rig.rendered.scrolls)")
    }

    // clear-clause: linked-scrolling#6.1
    @Test("linked-scrolling#6.1: a rendered-pane scroll leader window from a user scroll also blocks the re-render alignment")
    func rerenderAfterUserScroll() async {
        let rig = DLinkRig(linked: true)
        defer { rig.cleanUp() }
        rig.source.line = 200
        await rig.report(.rendered, 150, atMs: 0)           // the rendered pane leads until 300 ms
        rig.clock.at(ms: 100)
        rig.controller.renderedPaneDidReload()
        await rig.flush()
        #expect(rig.rendered.scrolls.isEmpty, "clause 6.1: rendered leads after its own report, expected no alignment, got \(rig.rendered.scrolls)")
    }
}
