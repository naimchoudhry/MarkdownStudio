import AppKit
import Foundation
import UniformTypeIdentifiers
import WindowPlacementContract
import WindowPlacement

/// A fresh user-defaults suite, removed when `run` finishes.
func withTempDefaults<T>(_ body: (UserDefaults) throws -> T) rethrows -> T {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("clear-audit-defaults-\(UUID().uuidString)", isDirectory: true)
    try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let name = dir.appendingPathComponent("suite").path
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    defer {
        defaults.removePersistentDomain(forName: name)
        try? FileManager.default.removeItem(at: dir)
    }
    return try body(defaults)
}

func makeWindow() -> NSWindow {
    _ = NSApplication.shared
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
                          styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: true)
    window.isReleasedWhenClosed = false
    return window
}

/// A fake of the app around the placement controller. Files chosen in the open panel and the outcome of
/// opening each one are scripted; a window "appears" for a file by asking the controller to arrange it.
final class FakePlacementEnvironment: WindowPlacementEnvironment {
    var frontWindow: NSWindow?
    var newDocumentCount = 0
    var chooseCalls: [[UTType]] = []
    var filesToChoose: [URL] = []
    var openedURLs: [URL] = []
    /// Per-URL result of `openDocument` (default: true, a new window opened).
    var opensNewWindow: [URL: Bool] = [:]
    /// What the controller decided for the window each opened file produced, in order.
    var arrangements: [WindowArrangement] = []
    /// Set after the controller is made, so a fake "new window" can be arranged during `openDocument`.
    weak var controller: (any WindowPlacementControlling)?
    var windowsForOpened: [NSWindow] = []

    func frontDocumentWindow(excluding window: NSWindow) -> NSWindow? { frontWindow === window ? nil : frontWindow }
    func makeNewDocument() { newDocumentCount += 1 }
    func chooseFilesToOpen(types: [UTType]) async -> [URL] {
        chooseCalls.append(types)
        return filesToChoose
    }
    func openDocument(at url: URL) async -> Bool {
        openedURLs.append(url)
        let opens = opensNewWindow[url] ?? true
        if opens, let controller {
            let window = makeWindow()
            windowsForOpened.append(window)
            arrangements.append(controller.arrangement(forNewWindow: window, hasOtherDocumentWindow: true))
        }
        return opens
    }
}

struct Rig {
    let defaults: UserDefaults
    let environment: FakePlacementEnvironment
    let controller: any WindowPlacementControlling
    let types: [UTType]
}

/// A controller, already past the launch settle time unless `settled` is false.
func makeRig(_ defaults: UserDefaults, placement: OpenPlacement? = nil, settled: Bool = true) -> Rig {
    if let placement { defaults.set(placement.rawValue, forKey: OpenPlacement.key) }
    let environment = FakePlacementEnvironment()
    environment.frontWindow = makeWindow()
    let types: [UTType] = [.plainText, .html]
    let controller = WindowPlacementUnit.makeWindowPlacement(defaults: defaults, readableTypes: types, environment: environment)
    environment.controller = controller
    if settled { controller.launchDidSettle() }
    return Rig(defaults: defaults, environment: environment, controller: controller, types: types)
}

func url(_ name: String) -> URL { URL(fileURLWithPath: "/tmp/clear-audit/\(name)") }

func withTempDefaultsAsync<T>(_ body: (UserDefaults) async throws -> T) async rethrows -> T {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("clear-audit-defaults-\(UUID().uuidString)", isDirectory: true)
    try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let name = dir.appendingPathComponent("suite").path
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    defer {
        defaults.removePersistentDomain(forName: name)
        try? FileManager.default.removeItem(at: dir)
    }
    return try await body(defaults)
}
