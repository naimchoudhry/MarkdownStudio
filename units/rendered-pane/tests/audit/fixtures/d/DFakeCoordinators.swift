import Foundation
import FindReplaceContract
import LinkedScrollingContract

final class DFakeFindCoordinator: FindCoordinating {
    var engines: [FindTarget: any FindEngine] = [:]
    var updates: [FindResult] = []
    private(set) var activations: [FindTarget] = []

    func engine(_ engine: any FindEngine, didUpdate result: FindResult) { updates.append(result) }
    func paneDidBecomeActive(_ pane: FindTarget) { activations.append(pane) }
    func register(_ engine: any FindEngine, for pane: FindTarget) { engines[pane] = engine }
}

final class DFakeScrollCoordinator: ScrollCoordinating {
    var isLinked = true
    private(set) var registered: [ScrollPane: any LineScrollable] = [:]
    private(set) var reports: [(pane: ScrollPane, line: Double)] = []
    private(set) var holds: [(pane: ScrollPane, duration: Duration)] = []
    private(set) var reloads = 0

    func register(_ pane: any LineScrollable, as role: ScrollPane) { registered[role] = pane }
    func pane(_ pane: ScrollPane, didScrollTo line: Double) { reports.append((pane, line)) }
    func hold(leader pane: ScrollPane, for duration: Duration) { holds.append((pane, duration)) }
    func renderedPaneDidReload() { reloads += 1 }
    func clear() { reports = []; holds = [] }
}


final class DTextLog {
    var texts: [String] = []
}
