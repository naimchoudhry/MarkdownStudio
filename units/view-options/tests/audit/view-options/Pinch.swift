import Testing
import Foundation
import Observation
import ViewOptionsContract
import ViewOptions

private func makePinch(_ defaults: UserDefaults, storing zoom: Double? = nil) -> (any PinchToZooming, any ViewZoomControlling) {
    let controller = makeZoom(defaults, storing: zoom)
    return (Unit.makePinchToZoom(zoom: controller), controller)
}

/// Waits (polling) until `isPinching` is false or `limit` seconds have passed; returns the seconds waited.
private func secondsUntilNotPinching(_ pinch: any PinchToZooming, limit: Double) async -> Double {
    let clock = ContinuousClock()
    let begin = clock.now
    while pinch.isPinching, clock.now - begin < .seconds(limit) {
        try? await Task.sleep(for: .milliseconds(10))
    }
    let elapsed = clock.now - begin
    return Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
}

// MARK: - 3.1 Pinch handled by the app

// clear-clause: view-options#3.1
@Test("view-options#3.1: magnify events are taken by the app, not the web views or text views", .disabled("BACKLOG: needs a UI scenario test"))
func pinchHandledByApp() {
    // start() installs the app-wide handling; whether events reach the panes' own views, and that the web view's
    // own page magnification stays 1, can only be seen in the running app. Scenario: pinch over the rendered
    // pane; both panes zoom; the web view's magnification stays 1. Pinch over a window with no text still
    // stores the zoom when it ends.
}

// MARK: - 3.2 Factor

// clear-clause: view-options#3.2
@Test("view-options#3.2: start 1.0, events +0.1 (began) and +0.1 (changed) give factor 1.21")
func pinchFactorExample() {
    withSuite { defaults in
        let (pinch, _) = makePinch(defaults, storing: 1.0)
        let first = pinch.handleMagnify(phase: .began, magnification: 0.1)
        #expect(isClose(first, 1.1), "clause 3.2: after the first event expected 1.1, got \(first)")
        let second = pinch.handleMagnify(phase: .changed, magnification: 0.1)
        #expect(isClose(second, 1.21), "clause 3.2: expected 1.21, got \(second)")
    }
}

// clear-clause: view-options#3.2
@Test("view-options#3.2: start 2.5, event +0.5 (began) gives factor 1.2 (300%)")
func pinchFactorClampedAbove() {
    withSuite { defaults in
        let (pinch, _) = makePinch(defaults, storing: 2.5)
        let factor = pinch.handleMagnify(phase: .began, magnification: 0.5)
        #expect(isClose(factor, 1.2), "clause 3.2: expected 1.2, got \(factor)")
    }
}

// clear-clause: view-options#3.2
@Test("view-options#3.2: start 1.0, event -0.5 (began) gives factor 0.7")
func pinchFactorClampedBelow() {
    withSuite { defaults in
        let (pinch, _) = makePinch(defaults, storing: 1.0)
        let factor = pinch.handleMagnify(phase: .began, magnification: -0.5)
        #expect(isClose(factor, 0.7), "clause 3.2: expected 0.7, got \(factor)")
    }
}

// clear-clause: view-options#3.2
@Test("view-options#3.2: a magnification of -1 (factor 0) or less still stops at the lower limit")
func pinchFactorBelowZeroMultiplier() {
    for magnification in [-1.0, -1.5, -100.0] {
        withSuite { defaults in
            let (pinch, _) = makePinch(defaults, storing: 1.0)
            let factor = pinch.handleMagnify(phase: .began, magnification: magnification)
            #expect(isClose(factor, 0.7), "clause 3.2: magnification \(magnification) expected 0.7, got \(factor)")
        }
    }
}

// clear-clause: view-options#3.2
@Test("view-options#3.2: however far the user pinches, the zoom never passes 70% or 300%")
func pinchNeverPastLimits() {
    withSuite { defaults in
        let (pinch, _) = makePinch(defaults, storing: 1.0)
        var factor = 1.0
        for _ in 0 ..< 50 { factor = pinch.handleMagnify(phase: .changed, magnification: 0.5) }
        #expect(isClose(factor, 3.0), "clause 3.2: expected 3.0 at the upper limit, got \(factor)")
        for _ in 0 ..< 50 { factor = pinch.handleMagnify(phase: .changed, magnification: -0.5) }
        #expect(isClose(factor, 0.7), "clause 3.2: expected 0.7 at the lower limit, got \(factor)")
    }
}

// clear-clause: view-options#3.2
@Test("view-options#3.2: the factor is clamped on every event, so coming back from a limit is immediate")
func pinchClampPerEvent() {
    withSuite { defaults in
        let (pinch, _) = makePinch(defaults, storing: 1.0)
        let up = pinch.handleMagnify(phase: .began, magnification: 5.0)
        #expect(isClose(up, 3.0), "clause 3.2: expected 3.0, got \(up)")
        let back = pinch.handleMagnify(phase: .changed, magnification: -0.5)
        #expect(isClose(back, 1.5), "clause 3.2: expected 1.5 (3.0 × 0.5), got \(back)")
    }
}

// clear-clause: view-options#3.2
@Test("view-options#3.2: a began event takes the stored zoom as the start with factor 1, even in mid-pinch")
func pinchBeganRestarts() {
    withSuite { defaults in
        let (pinch, _) = makePinch(defaults, storing: 2.0)
        _ = pinch.handleMagnify(phase: .began, magnification: 0.3)
        let restarted = pinch.handleMagnify(phase: .began, magnification: 0.1)
        #expect(isClose(restarted, 1.1), "clause 3.2: expected factor 1.1 after a new began, got \(restarted)")
    }
}

// clear-clause: view-options#3.2
@Test("view-options#3.2: any event while no pinch is in progress starts one, from the stored zoom")
func pinchChangedStartsPinch() {
    withSuite { defaults in
        let (pinch, _) = makePinch(defaults, storing: 2.5)
        #expect(!pinch.isPinching, "clause 3.2: before any event expected not pinching")
        let factor = pinch.handleMagnify(phase: .changed, magnification: 0.1)
        #expect(isClose(factor, 1.1), "clause 3.2: a changed event with no pinch in progress expected factor 1.1, got \(factor)")
        #expect(pinch.isPinching, "clause 3.2: expected pinching after the event")
    }
    withSuite { defaults in
        let (pinch, _) = makePinch(defaults, storing: 1.0)
        let factor = pinch.handleMagnify(phase: .ended, magnification: 0.2)
        #expect(isClose(factor, 1.2), "clause 3.2: an ended event with no pinch in progress expected factor 1.2, got \(factor)")
        #expect(isClose(storedZoom(defaults) ?? 0, 1.2), "clause 3.4: expected 1.2 stored, got \(String(describing: storedZoom(defaults)))")
    }
}

// clear-clause: view-options#3.2, view-options#3.3, view-options#3.4
@Test("view-options#3.2: property: factors, clamping and the stored zoom agree with the reference over generated pinches")
func pinchProperty() {
    var rng = AuditSeed.generator(salt: 32)
    for iteration in 0 ..< 250 {
        withSuite { defaults in
            let start = Bool.random(using: &rng) ? ZoomOracle.levels.randomElement(using: &rng)! : Double.random(in: 0.7 ... 3.0, using: &rng)
            let (pinch, _) = makePinch(defaults, storing: start)
            var oracle = ZoomOracle.Pinch(stored: start)
            for pinchIndex in 0 ..< Int.random(in: 1 ... 3, using: &rng) {
                var phases: [PinchPhase] = [.began]
                phases += Array(repeating: .changed, count: Int.random(in: 0 ... 5, using: &rng))
                phases.append(Bool.random(using: &rng) ? .ended : .cancelled)
                let beforeStored = storedZoom(defaults)
                for phase in phases {
                    let magnification = Double.random(in: -0.6 ... 0.8, using: &rng)
                    let expected = oracle.handle(phase, magnification)
                    let actual = pinch.handleMagnify(phase: phase, magnification: magnification)
                    if phase == .began || phase == .changed {
                        #expect(isClose(actual, expected), "clause 3.2: iteration \(iteration) pinch \(pinchIndex) \(phase) \(magnification): expected factor \(expected), got \(actual). \(AuditSeed.note)")
                        #expect(oracle.start * actual >= 0.7 - 1e-9 && oracle.start * actual <= 3.0 + 1e-9, "clause 3.2: iteration \(iteration): zoom \(oracle.start * actual) outside 0.7...3.0. \(AuditSeed.note)")
                        #expect(storedZoom(defaults) == beforeStored, "clause 3.3: iteration \(iteration): the zoom was stored during the pinch. \(AuditSeed.note)")
                    }
                }
                let stored = storedZoom(defaults)
                #expect(stored != nil && isClose(stored!, oracle.stored!), "clause 3.4: iteration \(iteration) pinch \(pinchIndex): expected stored \(oracle.stored!), got \(String(describing: stored)). \(AuditSeed.note)")
            }
        }
    }
}

// MARK: - 3.3 During a pinch

// clear-clause: view-options#3.3
@Test("view-options#3.3: during a pinch the stored \"ViewZoom\" stays at the start value")
func pinchDoesNotStoreDuringPinch() {
    withSuite { defaults in
        let (pinch, zoom) = makePinch(defaults, storing: 1.5)
        for magnification in [0.1, 0.1, -0.05, 0.3] {
            _ = pinch.handleMagnify(phase: .changed, magnification: magnification)
            #expect(storedZoom(defaults) == 1.5, "clause 3.3: expected the stored zoom to stay 1.5, got \(String(describing: storedZoom(defaults)))")
            #expect(zoom.zoom == 1.5, "clause 3.3: expected the zoom to stay 1.5 (no re-layout), got \(zoom.zoom)")
        }
    }
    withSuite { defaults in
        let (pinch, zoom) = makePinch(defaults)
        _ = pinch.handleMagnify(phase: .began, magnification: 0.2)
        #expect(defaults.object(forKey: "ViewZoom") == nil, "clause 3.3: nothing may be stored during a pinch, got \(String(describing: defaults.object(forKey: "ViewZoom")))")
        #expect(zoom.zoom == 1.0, "clause 3.3: expected 1.0, got \(zoom.zoom)")
    }
}

// clear-clause: view-options#3.3
@Test("view-options#3.3: the panes are magnified as images about the pinch point, and not laid out again until the pinch ends", .disabled("BACKLOG: needs a UI scenario test"))
func pinchMagnifiesPanesAsImages() {
    // Scenario: pinch over the source pane; both panes' content scales about the pinch point (or the nearest
    // point inside a pane it isn't over) without re-laying out text on each event.
}

// MARK: - 3.4 Ending a pinch

// clear-clause: view-options#3.4
@Test("view-options#3.4: factor 1.21 from 1.0 stores 1.21")
func pinchEndStoresFactor() {
    withSuite { defaults in
        let (pinch, zoom) = makePinch(defaults, storing: 1.0)
        _ = pinch.handleMagnify(phase: .began, magnification: 0.21)
        _ = pinch.handleMagnify(phase: .ended, magnification: 0)
        #expect(isClose(storedZoom(defaults) ?? 0, 1.21), "clause 3.4: expected 1.21 stored, got \(String(describing: storedZoom(defaults)))")
        #expect(isClose(zoom.zoom, 1.21), "clause 3.4: expected the zoom 1.21, got \(zoom.zoom)")
    }
}

// clear-clause: view-options#3.4
@Test("view-options#3.4: factors 0.97 and 1.03 snap to exactly 1.0, 1.05 stays 1.05")
func pinchEndSnapsToActualSize() {
    for (magnification, expected) in [(-0.03, 1.0), (0.03, 1.0), (0.05, 1.05)] {
        withSuite { defaults in
            let (pinch, _) = makePinch(defaults, storing: 1.0)
            _ = pinch.handleMagnify(phase: .began, magnification: magnification)
            _ = pinch.handleMagnify(phase: .ended, magnification: 0)
            let stored = storedZoom(defaults)
            if expected == 1.0 {
                #expect(stored == 1.0, "clause 3.4: factor \(1 + magnification) expected exactly 1.0, got \(String(describing: stored))")
            } else {
                #expect(isClose(stored ?? 0, expected), "clause 3.4: factor \(1 + magnification) expected \(expected), got \(String(describing: stored))")
            }
        }
    }
}

// clear-clause: view-options#3.4
@Test("view-options#3.4: just inside 0.04 of 100% snaps, just outside rounds to a whole percentage")
func pinchSnapBoundary() {
    let cases: [(Double, Double)] = [(0.9601, 1.0), (1.0399, 1.0), (0.9599, 0.96), (1.0401, 1.04), (0.99, 1.0), (1.01, 1.0), (1.0, 1.0)]
    for (factor, expected) in cases {
        withSuite { defaults in
            let (pinch, _) = makePinch(defaults, storing: 1.0)
            _ = pinch.handleMagnify(phase: .began, magnification: factor - 1)
            _ = pinch.handleMagnify(phase: .ended, magnification: 0)
            let stored = storedZoom(defaults)
            #expect(isClose(stored ?? 0, expected), "clause 3.4: factor \(factor) expected \(expected), got \(String(describing: stored))")
            if expected == 1.0 { #expect(stored == 1.0, "clause 3.4: factor \(factor) expected exactly 1.0, got \(String(describing: stored))") }
        }
    }
}

// clear-clause: view-options#3.4
@Test("view-options#3.4: factor 1.234 from 1.0 stores 1.23 (a whole percentage); halves round up")
func pinchEndRoundsToWholePercentage() {
    for (factor, expected) in [(1.234, 1.23), (1.236, 1.24), (1.125, 1.13), (2.0004, 2.0), (1.5049, 1.5)] {
        withSuite { defaults in
            let (pinch, _) = makePinch(defaults, storing: 1.0)
            _ = pinch.handleMagnify(phase: .began, magnification: factor - 1)
            _ = pinch.handleMagnify(phase: .ended, magnification: 0)
            let stored = storedZoom(defaults)
            #expect(isClose(stored ?? 0, expected), "clause 3.4: factor \(factor) expected \(expected), got \(String(describing: stored))")
        }
    }
}

// clear-clause: view-options#3.4
@Test("view-options#3.4: the zoom is start × factor, so a pinch from 2.0 by 1.2 stores 2.4; the ending event's magnification counts")
func pinchEndAppliesLastEvent() {
    withSuite { defaults in
        let (pinch, _) = makePinch(defaults, storing: 2.0)
        _ = pinch.handleMagnify(phase: .began, magnification: 0.1)
        _ = pinch.handleMagnify(phase: .ended, magnification: 0.0909090909090909)
        #expect(isClose(storedZoom(defaults) ?? 0, 2.4), "clause 3.4: expected 2.4, got \(String(describing: storedZoom(defaults)))")
    }
    withSuite { defaults in
        let (pinch, _) = makePinch(defaults, storing: 1.0)
        _ = pinch.handleMagnify(phase: .began, magnification: 0.0)
        _ = pinch.handleMagnify(phase: .ended, magnification: 0.3)
        #expect(isClose(storedZoom(defaults) ?? 0, 1.3), "clause 3.4: expected 1.3 (the ended event's magnification applies), got \(String(describing: storedZoom(defaults)))")
    }
}

// clear-clause: view-options#3.4
@Test("view-options#3.4: a cancelled pinch also stores its zoom")
func pinchCancelledStores() {
    withSuite { defaults in
        let (pinch, zoom) = makePinch(defaults, storing: 1.0)
        _ = pinch.handleMagnify(phase: .began, magnification: 0.5)
        _ = pinch.handleMagnify(phase: .cancelled, magnification: 0)
        #expect(isClose(storedZoom(defaults) ?? 0, 1.5), "clause 3.4: expected 1.5 stored after a cancelled pinch, got \(String(describing: storedZoom(defaults)))")
        #expect(isClose(zoom.zoom, 1.5), "clause 3.4: expected the zoom 1.5, got \(zoom.zoom)")
    }
}

// clear-clause: view-options#3.4
@Test("view-options#3.4: the stored zoom never exceeds the limits, and a second pinch starts from the zoom the first stored")
func pinchEndLimitsAndNextPinch() {
    withSuite { defaults in
        let (pinch, _) = makePinch(defaults, storing: 2.5)
        _ = pinch.handleMagnify(phase: .began, magnification: 4.0)
        _ = pinch.handleMagnify(phase: .ended, magnification: 0)
        #expect(isClose(storedZoom(defaults) ?? 0, 3.0), "clause 3.4: expected 3.0, got \(String(describing: storedZoom(defaults)))")
    }
    withSuite { defaults in
        let (pinch, _) = makePinch(defaults, storing: 1.0)
        _ = pinch.handleMagnify(phase: .began, magnification: 0.1)
        _ = pinch.handleMagnify(phase: .ended, magnification: 0)
        let second = pinch.handleMagnify(phase: .began, magnification: 0.1)
        #expect(isClose(second, 1.1), "clause 3.2: the second pinch expected a fresh factor 1.1, got \(second)")
        _ = pinch.handleMagnify(phase: .ended, magnification: 0)
        #expect(isClose(storedZoom(defaults) ?? 0, 1.21), "clause 3.4: expected 1.21 after two pinches of 1.1, got \(String(describing: storedZoom(defaults)))")
    }
}

/// A zoom that isn't the unit's own class: it records every `setZoom(_:)` call and stores nothing else.
@Observable
final class SpyZoom: ViewZoomControlling {
    var zoom: Double
    var calls: [Double] = []
    init(zoom: Double) { self.zoom = zoom }
    var canZoomIn: Bool { zoom < 3.0 }
    var canZoomOut: Bool { zoom > 0.7 }
    func zoomIn() {}
    func zoomOut() {}
    func actualSize() {}
    func setZoom(_ zoom: Double) { calls.append(zoom); self.zoom = zoom }
    func percentageText() -> String { "\(Int((zoom * 100).rounded()))%" }
}

// clear-clause: view-options#3.4
@Test("view-options#3.4: a pinch made with another ViewZoomControlling calls its setZoom(1.21) once, at the end: start 1.0, factor 1.21")
func pinchStoresThroughSetZoom() {
    let spy = SpyZoom(zoom: 1.0)
    let pinch = Unit.makePinchToZoom(zoom: spy)
    _ = pinch.handleMagnify(phase: .began, magnification: 0.1)
    _ = pinch.handleMagnify(phase: .changed, magnification: 0.1)
    #expect(spy.calls.isEmpty, "clause 3.4: expected no setZoom during the pinch, got \(spy.calls)")
    _ = pinch.handleMagnify(phase: .ended, magnification: 0)
    #expect(spy.calls.count == 1, "clause 3.4: expected exactly one setZoom call, got \(spy.calls)")
    #expect(isClose(spy.calls.first ?? 0, 1.21), "clause 3.4: expected setZoom(1.21), got \(spy.calls)")
    #expect(isClose(spy.zoom, 1.21), "clause 3.4: expected the zoom 1.21, got \(spy.zoom)")
}

// clear-clause: view-options#3.4
@Test("view-options#3.4: through any zoom, a snapped pinch calls setZoom(1.0) exactly, a cancelled one also calls it, and the start is that zoom's stored zoom")
func pinchThroughSetZoomSnapCancelAndStart() {
    let snapped = SpyZoom(zoom: 1.0)
    let pinch = Unit.makePinchToZoom(zoom: snapped)
    _ = pinch.handleMagnify(phase: .began, magnification: 0.03)
    _ = pinch.handleMagnify(phase: .ended, magnification: 0)
    #expect(snapped.calls == [1.0], "clause 3.4: factor 1.03 expected setZoom(1.0), got \(snapped.calls)")

    let cancelled = SpyZoom(zoom: 2.0)
    let second = Unit.makePinchToZoom(zoom: cancelled)
    let factor = second.handleMagnify(phase: .began, magnification: 0.25)
    #expect(isClose(factor, 1.25), "clause 3.2: expected factor 1.25 from the spy's zoom 2.0, got \(factor)")
    _ = second.handleMagnify(phase: .cancelled, magnification: 0)
    #expect(cancelled.calls.count == 1 && isClose(cancelled.calls[0], 2.5), "clause 3.4: expected setZoom(2.5) once after a cancelled pinch, got \(cancelled.calls)")

    let clamped = SpyZoom(zoom: 2.5)
    let third = Unit.makePinchToZoom(zoom: clamped)
    _ = third.handleMagnify(phase: .began, magnification: 4.0)
    _ = third.handleMagnify(phase: .ended, magnification: 0)
    #expect(clamped.calls.count == 1 && isClose(clamped.calls[0], 3.0), "clause 3.4: expected setZoom(3.0), got \(clamped.calls)")
}

// clear-clause: view-options#3.4
@Test("view-options#3.4: the panes' magnification is removed, without animation, once laid out at the new zoom", .disabled("BACKLOG: needs a UI scenario test"))
func pinchMagnificationRemoved() {
    // Scenario: pinch, release; the panes show the text at the new zoom with no residual image magnification and no animation.
}

// clear-clause: view-options#3.4
@Test("view-options#3.4: fuzz: arbitrary event sequences never crash, never store a fractional percentage, never leave the limits")
func pinchFuzz() {
    var rng = AuditSeed.generator(salt: 34)
    let phases: [PinchPhase] = [.began, .changed, .ended, .cancelled]
    for iteration in 0 ..< 200 {
        withSuite { defaults in
            let (pinch, zoom) = makePinch(defaults)
            for _ in 0 ..< Int.random(in: 1 ... 30, using: &rng) {
                let magnification = [Double.random(in: -3 ... 3, using: &rng), 0, -1, 1e-12, 100].randomElement(using: &rng)!
                let factor = pinch.handleMagnify(phase: phases.randomElement(using: &rng)!, magnification: magnification)
                #expect(factor.isFinite && factor > 0, "clause 3.2: iteration \(iteration): factor \(factor) must be positive and finite. \(AuditSeed.note)")
                #expect(zoom.zoom >= 0.7 - 1e-9 && zoom.zoom <= 3.0 + 1e-9, "clause 3.4: iteration \(iteration): stored zoom \(zoom.zoom) outside the limits. \(AuditSeed.note)")
                if let stored = storedZoom(defaults), stored != 1.0 {
                    #expect(abs(stored * 100 - (stored * 100).rounded()) < 1e-6, "clause 3.4: iteration \(iteration): stored \(stored) isn't a whole percentage. \(AuditSeed.note)")
                }
            }
        }
    }
}

// MARK: - 3.5 isPinching

// clear-clause: view-options#3.5
@Test("view-options#3.5: before any pinch false; after a began event true; during the pinch true")
func isPinchingDuringPinch() {
    withSuite { defaults in
        let (pinch, _) = makePinch(defaults, storing: 1.0)
        #expect(!pinch.isPinching, "clause 3.5: before any pinch expected false")
        _ = pinch.handleMagnify(phase: .began, magnification: 0.1)
        #expect(pinch.isPinching, "clause 3.5: after a began event expected true")
        for _ in 0 ..< 5 {
            _ = pinch.handleMagnify(phase: .changed, magnification: 0.01)
            #expect(pinch.isPinching, "clause 3.5: during the pinch expected true")
        }
    }
}

// clear-clause: view-options#3.5
@Test("view-options#3.5: no more than half a second after an ended event, isPinching is false")
func isPinchingEndsAfterEnded() async {
    await withSuiteAsync { defaults in
        let (pinch, _) = makePinch(defaults, storing: 1.0)
        _ = pinch.handleMagnify(phase: .began, magnification: 0.2)
        _ = pinch.handleMagnify(phase: .ended, magnification: 0.0)
        // The limit is half a second; allow a little scheduling slack on top.
        let waited = await secondsUntilNotPinching(pinch, limit: 0.65)
        #expect(!pinch.isPinching, "clause 3.5: expected false within half a second of the ended event, still true after \(waited) s")
        #expect(waited <= 0.6, "clause 3.5: expected false within 0.5 s, took \(waited) s")
    }
}

// clear-clause: view-options#3.5
@Test("view-options#3.5: a cancelled pinch also stops reporting isPinching within half a second")
func isPinchingEndsAfterCancelled() async {
    await withSuiteAsync { defaults in
        let (pinch, _) = makePinch(defaults, storing: 1.0)
        _ = pinch.handleMagnify(phase: .began, magnification: 0.2)
        _ = pinch.handleMagnify(phase: .cancelled, magnification: 0.0)
        let waited = await secondsUntilNotPinching(pinch, limit: 0.65)
        #expect(!pinch.isPinching, "clause 3.5: expected false within half a second of the cancelled event, still true after \(waited) s")
    }
}

// clear-clause: view-options#3.5
@Test("view-options#3.5: a new pinch begun just after one ended keeps reporting isPinching while it is in progress")
func isPinchingSecondPinchNotCut() async {
    await withSuiteAsync { defaults in
        let (pinch, _) = makePinch(defaults, storing: 1.0)
        _ = pinch.handleMagnify(phase: .began, magnification: 0.2)
        _ = pinch.handleMagnify(phase: .ended, magnification: 0.0)
        _ = pinch.handleMagnify(phase: .began, magnification: 0.1)
        try? await Task.sleep(for: .milliseconds(700))
        #expect(pinch.isPinching, "clause 3.5: the second pinch is still in progress, expected true")
        _ = pinch.handleMagnify(phase: .ended, magnification: 0.0)
        let waited = await secondsUntilNotPinching(pinch, limit: 0.65)
        #expect(!pinch.isPinching, "clause 3.5: expected false after the second pinch ended, still true after \(waited) s")
    }
}
