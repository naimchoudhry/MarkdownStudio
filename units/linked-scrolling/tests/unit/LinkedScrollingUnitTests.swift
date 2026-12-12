// Builder tests: a check while building, never evidence.
import Foundation
import Testing
import LinkedScrollingContract
import LinkedScrolling

@MainActor
final class FakePane: LineScrollable {
    var line: Double
    var scrolledTo: [Double] = []
    init(_ line: Double) { self.line = line }
    func currentLine() async -> Double { line }
    func scroll(toLine line: Double) { scrolledTo.append(line) }
}

@MainActor
final class Clock {
    var time = ContinuousClock.now
    func advance(_ ms: Int) { time += .milliseconds(ms) }
}

/// A settings suite of the test's own, named by a path in a temporary folder so that nothing is left in
/// `~/Library/Preferences`. The folder goes when the test ends.
final class TemporaryDefaults {
    let dir = FileManager.default.temporaryDirectory
        .appendingPathComponent("LinkedScrollingUnitTests-\(UUID().uuidString)", isDirectory: true)
    let name: String
    let defaults: UserDefaults

    init() {
        try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        name = dir.appendingPathComponent("suite").path
        defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
    }

    deinit {
        UserDefaults(suiteName: name)?.removePersistentDomain(forName: name)
        try? FileManager.default.removeItem(at: dir)
    }
}

@MainActor
struct LinkedScrollingTests {
    let store = TemporaryDefaults()
    var defaults: UserDefaults { store.defaults }
    let clock = Clock()

    func make(pinching: @escaping () -> Bool = { false }) -> any LinkedScrollingControlling {
        LinkedScrollingUnit.makeController(defaults: defaults, now: { [clock] in clock.time }, isPinching: pinching)
    }

    @Test func storedSettings() {
        defaults.set("html", forKey: LinkedScrollingDefaults.anchorKey)
        let controller = make()
        #expect(!controller.isLinked)
        #expect(controller.anchor == .source)
        controller.toggleLinked()
        #expect(defaults.bool(forKey: LinkedScrollingDefaults.linkedKey))
        controller.anchor = .rendered
        #expect(defaults.string(forKey: LinkedScrollingDefaults.anchorKey) == "rendered")
        controller.anchor = .source
        #expect(defaults.string(forKey: LinkedScrollingDefaults.anchorKey) == "markdown")
    }

    @Test func linkingAligns() async {
        let controller = make()
        let source = FakePane(40), rendered = FakePane(3)
        controller.register(rendered, as: .rendered)
        clock.advance(2000)
        controller.register(source, as: .source)
        controller.setLinked(true)
        await controller.settle()
        #expect(rendered.scrolledTo == [40])
    }

    @Test func leaderWindow() {
        let controller = make()
        let source = FakePane(0), rendered = FakePane(0)
        controller.register(source, as: .source)
        controller.register(rendered, as: .rendered)
        controller.setLinked(true)
        controller.pane(.source, didScrollTo: 1)
        clock.advance(120)
        controller.pane(.rendered, didScrollTo: 2)
        clock.advance(80)
        controller.pane(.source, didScrollTo: 3)
        clock.advance(320)
        controller.pane(.rendered, didScrollTo: 4)
        #expect(rendered.scrolledTo == [1, 3])
        #expect(source.scrolledTo == [4])
    }

    @Test func pinchingIgnored() {
        let controller = make(pinching: { true })
        let source = FakePane(0), rendered = FakePane(0)
        controller.register(source, as: .source)
        controller.register(rendered, as: .rendered)
        controller.setLinked(true)
        controller.pane(.source, didScrollTo: 10)
        #expect(rendered.scrolledTo.isEmpty)
    }

    @Test func reshownSourcePaneFollows() {
        let controller = make()
        let rendered = FakePane(300), source = FakePane(0)
        controller.setLinked(true)
        controller.register(rendered, as: .rendered)
        controller.register(source, as: .source)
        controller.pane(.source, didScrollTo: 0)
        #expect(rendered.scrolledTo.isEmpty)
        controller.renderedPaneDidReload()
        #expect(source.scrolledTo.isEmpty)
    }

    @Test func menuItems() {
        let items = LinkedScrollingUnit.viewMenuItems(sourceName: "HTML")
        #expect(items.map(\.title) == ["Toggle Linked Scrolling", "Align Rendered to HTML", "Align HTML to Rendered"])
        #expect(items.map(\.shortcutKey) == ["l", nil, nil])
    }

    @Test func linkedSettingIsShared() async {
        let a = make(), b = make()
        let aSource = FakePane(40), aRendered = FakePane(3)
        let bSource = FakePane(0), bRendered = FakePane(90)
        b.anchor = .rendered
        for (controller, source, rendered) in [(a, aSource, aRendered), (b, bSource, bRendered)] {
            controller.register(rendered, as: .rendered)
            clock.advance(2000)
            controller.register(source, as: .source)
        }
        a.anchor = .source
        a.setLinked(true)
        #expect(b.isLinked)
        await a.settle()
        await b.settle()
        #expect(aRendered.scrolledTo == [40])
        #expect(bSource.scrolledTo == [90])
        #expect(b.anchor == .rendered)
        #expect(make().isLinked)
        b.toggleLinked()
        #expect(!a.isLinked)
        #expect(!defaults.bool(forKey: LinkedScrollingDefaults.linkedKey))
    }

    @Test func closedControllerIsReleased() {
        weak var closed: (any LinkedScrollingControlling)?
        let open = make()
        do {
            let controller = make()
            controller.setLinked(true)
            closed = controller
        }
        #expect(closed == nil)
        open.setLinked(false)
        #expect(make().isLinked == false)
    }
}
