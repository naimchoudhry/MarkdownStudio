// clear-implements: view-options#1.1
// clear-implements: view-options#1.2
// clear-implements: view-options#1.3
// clear-implements: view-options#1.4
// clear-implements: view-options#1.5
// clear-implements: view-options#2.1
// clear-implements: view-options#2.2
// clear-implements: view-options#2.3
// clear-implements: view-options#2.4
import Foundation
import Observation
import ViewOptionsContract

/// The app-wide text zoom for both panes and the guide, stored in user defaults so it's remembered.
/// One for the app; views read `zoom`, which updates them when it changes.
@Observable
final class ViewZoom: ViewZoomControlling {
    @ObservationIgnored private let defaults: UserDefaults
    /// Bumped on every change, so observers of `zoom` (read from user defaults) update.
    private var revision = 0

    private static let levels = ViewZoomSettings.levels

    init(defaults: UserDefaults) {
        self.defaults = defaults
    }

    var zoom: Double {
        _ = revision
        let value = defaults.double(forKey: ViewZoomSettings.key)
        return value > 0 ? value : ViewZoomSettings.defaultZoom
    }

    var canZoomIn: Bool { zoom < Self.levels.last! - 0.001 }
    var canZoomOut: Bool { zoom > Self.levels.first! + 0.001 }

    func zoomIn() {
        let current = zoom
        set(Self.levels.first { $0 > current + 0.001 } ?? Self.levels.last!)
    }

    func zoomOut() {
        let current = zoom
        set(Self.levels.last { $0 < current - 0.001 } ?? Self.levels.first!)
    }

    func actualSize() {
        set(1)
    }

    func percentageText() -> String {
        Self.percentage(zoom)
    }

    static func percentage(_ zoom: Double) -> String {
        "\(Int((zoom * 100).rounded()))%"
    }

    /// Stores `zoom` as given within 70%–300%, not snapped to a level; pinch to zoom uses it for the zoom it
    /// settles on. A value that isn't a number is ignored.
    func setZoom(_ zoom: Double) {
        guard !zoom.isNaN else { return }
        set(min(max(zoom, ViewZoomSettings.minimumZoom), ViewZoomSettings.maximumZoom))
    }

    private func set(_ zoom: Double) {
        defaults.set(zoom, forKey: ViewZoomSettings.key)
        revision += 1
    }
}
