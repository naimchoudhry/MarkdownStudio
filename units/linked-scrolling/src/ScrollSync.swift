// clear-implements: linked-scrolling#1.5
// clear-implements: linked-scrolling#2.1
// clear-implements: linked-scrolling#2.2
// clear-implements: linked-scrolling#2.4
// clear-implements: linked-scrolling#2.5
// clear-implements: linked-scrolling#3.1
// clear-implements: linked-scrolling#3.2
// clear-implements: linked-scrolling#3.3
// clear-implements: linked-scrolling#4.1
// clear-implements: linked-scrolling#4.2
// clear-implements: linked-scrolling#4.3
// clear-implements: linked-scrolling#4.4
// clear-implements: linked-scrolling#5.1
// clear-implements: linked-scrolling#6.1
import Foundation
import Observation
import LinkedScrollingContract

/// Keeps the source and rendered panes aligned while scrolling, when linked.
///
/// The conformance's main-actor isolation is written out, not inferred: Xcode 26's compiler can reject an inferred
/// one for a protocol that refines another, as `LinkedScrollingControlling` refines `ScrollCoordinating`.
@Observable
final class ScrollSync: @MainActor LinkedScrollingControlling {
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let now: () -> ContinuousClock.Instant
    @ObservationIgnored private let isPinching: () -> Bool

    /// When on, scrolling either pane scrolls the other to the matching position. One setting for the app: every
    /// controller made from the same defaults follows a change made in any of them.
    private(set) var isLinked: Bool

    /// The pane the other one snaps to when linking is turned on. Each window keeps its own once made.
    var anchor: ScrollPane {
        didSet { defaults.set(StoredScrollAnchor(anchor).rawValue, forKey: LinkedScrollingDefaults.anchorKey) }
    }

    @ObservationIgnored private weak var sourcePane: LineScrollable?
    @ObservationIgnored private weak var renderedPane: LineScrollable?

    /// The pane the user is currently scrolling. Scroll reports from the other pane are echoes of
    /// our own programmatic scrolling until the leader has been still for a moment.
    @ObservationIgnored private var leader: ScrollPane?
    @ObservationIgnored private var leaderUntil: ContinuousClock.Instant
    private static let leaderHold = Duration.milliseconds(300)
    /// The last alignment started; each waits for the one before.
    @ObservationIgnored private var lastAlignment: Task<Void, Never>?
    /// Watches the defaults, so a change of the linked setting made by another controller applies here at once.
    @ObservationIgnored private var defaultsObserver: NSObjectProtocol?

    init(defaults: UserDefaults, now: @escaping () -> ContinuousClock.Instant, isPinching: @escaping () -> Bool) {
        self.defaults = defaults
        self.now = now
        self.isPinching = isPinching
        isLinked = defaults.bool(forKey: LinkedScrollingDefaults.linkedKey)
        anchor = StoredScrollAnchor(rawValue: defaults.string(forKey: LinkedScrollingDefaults.anchorKey) ?? "")?.pane ?? .source
        leaderUntil = now()
        // Posted synchronously by the change, so the other controllers follow before `setLinked` returns. Changes
        // made off the main thread are some other setting's, but are checked too.
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification, object: nil, queue: nil
        ) { [weak self] _ in
            if Thread.isMainThread {
                MainActor.assumeIsolated { self?.followStoredLinked() }
            } else {
                Task { @MainActor in self?.followStoredLinked() }
            }
        }
    }

    isolated deinit {
        if let defaultsObserver { NotificationCenter.default.removeObserver(defaultsObserver) }
    }

    func setLinked(_ linked: Bool) {
        let wasLinked = isLinked
        isLinked = linked
        defaults.set(linked, forKey: LinkedScrollingDefaults.linkedKey)
        if linked && !wasLinked { align(to: nil) }
    }

    /// Follows the stored setting when another controller changed it, aligning to this window's own anchor when
    /// that turned linking on.
    private func followStoredLinked() {
        let linked = defaults.bool(forKey: LinkedScrollingDefaults.linkedKey)
        guard linked != isLinked else { return }
        isLinked = linked
        if linked { align(to: nil) }
    }

    func toggleLinked() {
        setLinked(!isLinked)
    }

    /// A (re)created source pane starts at the top. Until it has been brought to the rendered pane's
    /// position, it follows: anything it reports meanwhile must not scroll the rendered pane.
    func register(_ pane: LineScrollable, as role: ScrollPane) {
        switch role {
        case .source:
            let isReappearing = renderedPane != nil
            sourcePane = pane
            guard isReappearing else { return }
            leader = .rendered
            leaderUntil = now() + .seconds(1)
        case .rendered:
            renderedPane = pane
        }
    }

    /// Makes `pane` the leader for a moment, so scrolling reported by the other pane is ignored.
    func hold(leader pane: ScrollPane, for duration: Duration) {
        let until = now() + duration
        leaderUntil = leader == pane ? max(leaderUntil, until) : until
        leader = pane
    }

    /// Scrolls the other pane to match `pane` (by default, the chosen anchor) once.
    func align(to pane: ScrollPane?) {
        let leader = pane ?? anchor
        let (source, follower) = leader == .source ? (sourcePane, renderedPane) : (renderedPane, sourcePane)
        guard let source, let follower else { return }
        // Keep any longer hold already in place for this leader (see `register(_:as:)`).
        let until = now() + Self.leaderHold
        leaderUntil = self.leader == leader ? max(leaderUntil, until) : until
        self.leader = leader
        let previous = lastAlignment
        lastAlignment = Task {
            await previous?.value
            let line = await source.currentLine()
            follower.scroll(toLine: line)
        }
    }

    func settle() async {
        while let task = lastAlignment {
            await task.value
            if lastAlignment == task { return }
        }
    }

    func pane(_ pane: ScrollPane, didScrollTo line: Double) {
        guard isLinked, !isPinching() else { return }
        let now = now()
        if let leader, leader != pane, now < leaderUntil { return }
        leader = pane
        leaderUntil = now + Self.leaderHold
        (pane == .source ? renderedPane : sourcePane)?.scroll(toLine: line)
    }

    /// The rendered pane re-renders after source edits; keep it aligned with the source being edited.
    func renderedPaneDidReload() {
        guard isLinked else { return }
        // Not while a just-shown source pane is still being brought to the rendered pane's position.
        if leader == .rendered, now() < leaderUntil { return }
        align(to: .source)
    }

    func perform(_ command: LinkedScrollingCommand) {
        switch command {
        case .toggleLinking: toggleLinked()
        case .alignRenderedToSource: align(to: .source)
        case .alignSourceToRendered: align(to: .rendered)
        }
    }
}
