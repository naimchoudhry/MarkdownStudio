import Foundation
import Observation
import ViewOptionsContract
import ViewOptions

typealias Unit = ViewOptionsUnit

/// A fresh user-defaults suite, removed when the body returns.
func withSuite<T>(_ body: (UserDefaults) throws -> T) rethrows -> T {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("clear-audit-defaults-\(UUID().uuidString)", isDirectory: true)
    try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let name = dir.appendingPathComponent("suite").path
    let defaults = UserDefaults(suiteName: name)!
    defer {
        defaults.removePersistentDomain(forName: name)
        try? FileManager.default.removeItem(at: dir)
    }
    return try body(defaults)
}

func withSuiteAsync<T>(_ body: (UserDefaults) async throws -> T) async rethrows -> T {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("clear-audit-defaults-\(UUID().uuidString)", isDirectory: true)
    try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let name = dir.appendingPathComponent("suite").path
    let defaults = UserDefaults(suiteName: name)!
    defer {
        defaults.removePersistentDomain(forName: name)
        try? FileManager.default.removeItem(at: dir)
    }
    return try await body(defaults)
}

/// A zoom controller over `defaults`, starting at `zoom` (stored as "ViewZoom") when given.
func makeZoom(_ defaults: UserDefaults, storing zoom: Double? = nil) -> any ViewZoomControlling {
    if let zoom { defaults.set(zoom, forKey: ViewZoomSettings.key) }
    return Unit.makeZoom(defaults: defaults)
}

func storedZoom(_ defaults: UserDefaults) -> Double? { defaults.object(forKey: ViewZoomSettings.key) as? Double }

func isClose(_ a: Double, _ b: Double, _ tolerance: Double = 1e-9) -> Bool { abs(a - b) <= tolerance }

/// Records the appearance values passed to `apply`.
final class AppearanceRecorder {
    var applied: [AppAppearance] = []
    func apply(_ appearance: AppAppearance) { applied.append(appearance) }
}

nonisolated final class ChangeFlag: @unchecked Sendable {
    nonisolated(unsafe) var fired = false
}

/// True when changing something inside `change` notifies an observer that read `read`.
func observationFires(read: () -> Void, change: () -> Void) -> Bool {
    let flag = ChangeFlag()
    withObservationTracking { read() } onChange: { flag.fired = true }
    change()
    return flag.fired
}
