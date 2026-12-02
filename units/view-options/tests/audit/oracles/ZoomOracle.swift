import Foundation
import ViewOptionsContract

/// Slow reference for the zoom rules (clauses 1.2 to 1.4, 2.1 to 2.4, 3.2 and 3.4), written from the spec.
enum ZoomOracle {
    static let levels = [0.7, 0.8, 0.9, 1.0, 1.1, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0]

    static func zoom(stored: Double?) -> Double {
        guard let stored, stored > 0 else { return 1.0 }
        return stored
    }

    static func zoomIn(_ zoom: Double) -> Double { levels.first { $0 > zoom + 0.001 } ?? 3.0 }
    static func zoomOut(_ zoom: Double) -> Double { levels.last { $0 < zoom - 0.001 } ?? 0.7 }
    static func canZoomIn(_ zoom: Double) -> Bool { 3.0 - zoom > 0.001 }
    static func canZoomOut(_ zoom: Double) -> Bool { zoom - 0.7 > 0.001 }

    /// Whole percentage rounded to the nearest, halves away from zero.
    static func percentage(_ zoom: Double) -> String { "\(Int((zoom * 100).rounded(.toNearestOrAwayFromZero)))%" }

    /// The zoom a pinch ends with: exactly 1.0 within 0.04 of 100%, else a whole percentage.
    static func settled(_ zoom: Double) -> Double {
        if abs(zoom - 1.0) < 0.04 { return 1.0 }
        return (zoom * 100).rounded(.toNearestOrAwayFromZero) / 100
    }

    /// One pinch's state, following 3.2 and 3.4.
    struct Pinch {
        var stored: Double?
        var start = 1.0
        var factor = 1.0
        var inProgress = false

        /// Returns the factor after the event.
        mutating func handle(_ phase: PinchPhase, _ magnification: Double) -> Double {
            if phase == .began || !inProgress {
                start = ZoomOracle.zoom(stored: stored)
                factor = 1.0
                inProgress = true
            }
            factor = min(max(factor * (1 + magnification), 0.7 / start), 3.0 / start)
            if phase == .ended || phase == .cancelled {
                stored = ZoomOracle.settled(start * factor)
                inProgress = false
            }
            return factor
        }
    }
}
