// Fakes for the linked-scrolling controller: panes with a settable line, a manual clock and a throwaway defaults suite.
import Foundation
import LinkedScrolling
import LinkedScrollingContract

final class DFakePane: LineScrollable {
    var line: Double
    private(set) var scrolls: [Double] = []

    init(line: Double = 0) { self.line = line }

    func currentLine() async -> Double { line }

    func scroll(toLine line: Double) {
        scrolls.append(line)
        self.line = line
    }
}

/// A clock the test moves by hand: `at(ms:)` sets the time since the start.
final class DClock {
    let origin = ContinuousClock.now
    private var offset: Duration = .zero

    func at(ms: Int) { offset = .milliseconds(ms) }
    var now: ContinuousClock.Instant { origin + offset }
}

final class DBox<T> {
    var value: T
    init(_ value: T) { self.value = value }
}

enum DDefaults {
    static func makeSuite() -> (UserDefaults, String) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("clear-audit-defaults-\(UUID().uuidString)", isDirectory: true)
        try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let name = dir.appendingPathComponent("suite").path
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return (defaults, name)
    }

    /// Ends a suite from `makeSuite`: empties the domain and removes the folder named by the suite path.
    static func end(_ defaults: UserDefaults, _ name: String) {
        defaults.removePersistentDomain(forName: name)
        try? FileManager.default.removeItem(at: URL(fileURLWithPath: name).deletingLastPathComponent())
    }
}

final class DLinkRig {
    let defaults: UserDefaults
    let suite: String
    let clock = DClock()
    let pinching = DBox(false)
    let controller: any LinkedScrollingControlling
    let source = DFakePane()
    let rendered = DFakePane()

    /// `linked` and `anchor` are written to the suite before the controller reads it; nil leaves them missing.
    init(linked: Bool? = nil, anchor: String? = nil, suite shared: (UserDefaults, String)? = nil, register: Bool = true) {
        (defaults, suite) = shared ?? DDefaults.makeSuite()
        if let linked { defaults.set(linked, forKey: LinkedScrollingDefaults.linkedKey) }
        if let anchor { defaults.set(anchor, forKey: LinkedScrollingDefaults.anchorKey) }
        let clock = self.clock, pinching = self.pinching
        controller = LinkedScrollingUnit.makeController(defaults: defaults, now: { clock.now }, isPinching: { pinching.value })
        if register {
            controller.register(source, as: .source)
            controller.register(rendered, as: .rendered)
        }
    }

    func cleanUp() { DDefaults.end(defaults, suite) }

    /// Waits for alignments, then lets any follow-up tasks run.
    func flush() async {
        await controller.settle()
        for _ in 0..<5 { await Task.yield() }
    }

    func report(_ pane: ScrollPane, _ line: Double, atMs ms: Int) async {
        clock.at(ms: ms)
        controller.pane(pane, didScrollTo: line)
        await flush()
    }

    var storedKeys: Set<String> {
        Set(defaults.persistentDomain(forName: suite)?.keys.map { $0 } ?? [])
    }
}
