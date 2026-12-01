import Foundation
import Observation
import FilePathDisplayContract
import FilePathDisplay

typealias Unit = FilePathDisplayUnit

func withSuite<T>(_ body: (UserDefaults) throws -> T) rethrows -> T {
    let name = "FilePathDisplayAudit.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defer { defaults.removePersistentDomain(forName: name) }
    return try body(defaults)
}

func fileURL(_ path: String) -> URL { URL(fileURLWithPath: path) }

/// Width in characters: the measure the clauses' examples use.
let characterMeasure: (String) -> Double = { Double($0.count) }

/// A measure where narrow letters count 1 and others 2, to show the unit uses the measure it is given.
let weightedMeasure: (String) -> Double = { text in
    text.reduce(0.0) { $0 + ("il.|/~…1 ".contains($1) ? 1.0 : 2.0) }
}

nonisolated final class ChangeFlag: @unchecked Sendable {
    nonisolated(unsafe) var fired = false
}

func observationFires(read: () -> Void, change: () -> Void) -> Bool {
    let flag = ChangeFlag()
    withObservationTracking { read() } onChange: { flag.fired = true }
    change()
    return flag.fired
}

func fit(_ path: String, width: Double, home: String = "/Users/sam", measure: (String) -> Double = characterMeasure) -> String {
    Unit.fittingTitle(for: fileURL(path), width: width, homeDirectory: home, measure: measure)
}
