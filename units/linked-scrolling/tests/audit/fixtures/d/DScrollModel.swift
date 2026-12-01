// Reference model of the leader rules (linked-scrolling#4.2, #4.4), written from the clauses.
import Foundation
import LinkedScrollingContract

struct DLeaderModel {
    var linked = true
    var leader: ScrollPane?
    var until = 0                // ms
    var pinching = false
    private(set) var scrolls: [ScrollPane: [Double]] = [.source: [], .rendered: []]

    static func other(_ p: ScrollPane) -> ScrollPane { p == .source ? .rendered : .source }

    mutating func report(_ pane: ScrollPane, _ line: Double, at t: Int) {
        guard linked, !pinching else { return }
        if leader == DLeaderModel.other(pane), t < until { return }
        leader = pane
        until = t + 300
        scrolls[DLeaderModel.other(pane), default: []].append(line)
    }

    mutating func hold(_ pane: ScrollPane, ms: Int, at t: Int) {
        if leader == pane { until = max(until, t + ms) } else { leader = pane; until = t + ms }
    }

    func scrolled(_ pane: ScrollPane) -> [Double] { scrolls[pane] ?? [] }
}
