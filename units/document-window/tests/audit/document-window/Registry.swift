import AppKit
import Combine
import Testing
import DocumentWindowContract
import DocumentWindow

// Requirement 5: The document in front

/// Counts `objectWillChange` emissions.
@MainActor
final class ChangeCounter {
    var count = 0
    private var cancellable: AnyCancellable?
    init(_ publisher: ObservableObjectPublisher) {
        cancellable = publisher.sink { [weak self] in self?.count += 1 }
    }
}

/// Two registered document windows A and B, and an unregistered guide window.
private struct Scene {
    let rig = RegistryRig()
    let a = Entry("A"), b = Entry("B")
    let windowA = makeWindow(), windowB = makeWindow(), guide = makeWindow()
    init() {
        rig.registry.register(a, for: windowA)
        rig.registry.register(b, for: windowB)
        rig.environment.orderedWindows = [windowA, windowB, guide]
    }
    var registry: any DocumentWindowRegistering<Entry> { rig.registry }
    var environment: FakeWindowEnvironment { rig.environment }
}

// clear-clause: document-window#5.1
@Test("document-window#5.1: the key window's document, else the main window's")
func currentKeyElseMain() {
    let s = Scene()
    s.environment.keyWindow = s.guide
    s.environment.mainWindow = s.windowA
    #expect(s.registry.current() === s.a, "clause 5.1: key guide, main A: expected A, got \(String(describing: s.registry.current()?.name))")
    s.environment.keyWindow = s.windowB
    #expect(s.registry.current() === s.b, "clause 5.1: key B, main A: expected B, got \(String(describing: s.registry.current()?.name))")
    s.environment.keyWindow = nil
    #expect(s.registry.current() === s.a, "clause 5.1: no key, main A: expected A, got \(String(describing: s.registry.current()?.name))")
}

// clear-clause: document-window#5.1
@Test("document-window#5.1: with neither window a registered document there is none; no document windows means nil")
func currentNone() {
    let s = Scene()
    s.environment.keyWindow = s.guide
    s.environment.mainWindow = s.guide
    #expect(s.registry.current() == nil, "clause 5.1: expected nil when key and main are the guide, got \(String(describing: s.registry.current()?.name))")
    s.environment.keyWindow = nil
    s.environment.mainWindow = nil
    #expect(s.registry.current() == nil, "clause 5.1: expected nil when a document window is neither key nor main, got \(String(describing: s.registry.current()?.name))")
    let empty = RegistryRig()
    #expect(empty.registry.current() == nil, "clause 5.1: expected nil with no document windows")
}

// clear-clause: document-window#5.1
@Test("document-window#5.1: current() is looked up when called, not from the last notification")
func currentLookedUpNow() {
    let s = Scene()
    s.environment.keyWindow = s.windowA
    #expect(s.registry.current() === s.a, "clause 5.1: expected A")
    s.environment.keyWindow = s.windowB   // no notification delivered
    #expect(s.registry.current() === s.b, "clause 5.1: expected B right after the change, got \(String(describing: s.registry.current()?.name))")
}

// clear-clause: document-window#5.1
@Test("document-window#5.1: current() follows key then main over random windows (property)")
func currentProperty() {
    var rng = SeededGenerator()
    let seed = rng.seed
    let s = Scene()
    let unregistered = makeWindow()
    let pool: [NSWindow?] = [nil, s.windowA, s.windowB, s.guide, unregistered]
    for _ in 0..<150 {
        let key = pool.randomElement(using: &rng)!
        let main = pool.randomElement(using: &rng)!
        s.environment.keyWindow = key
        s.environment.mainWindow = main
        func entry(_ window: NSWindow?) -> Entry? { window === s.windowA ? s.a : window === s.windowB ? s.b : nil }
        let expected = entry(key) ?? entry(main)
        #expect(s.registry.current() === expected, "clause 5.1: key \(key == nil), main: expected \(String(describing: expected?.name)), got \(String(describing: s.registry.current()?.name)) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: document-window#5.2
@Test("document-window#5.2: a window becoming key makes its document front; closing the key window leaves none")
func becomeKeyAndClose() {
    let s = Scene()
    s.environment.keyWindow = s.windowB
    s.registry.windowDidBecomeKey(s.windowB)
    #expect(s.registry.front === s.b, "clause 5.2: expected B in front, got \(String(describing: s.registry.front?.name))")
    s.registry.windowWillClose(s.windowB)
    #expect(s.registry.front == nil, "clause 5.2: expected no front document after the key window closed, got \(String(describing: s.registry.front?.name))")
}

// clear-clause: document-window#5.2
@Test("document-window#5.2: a closed window's document is forgotten, even if still reported key or main")
func closedForgotten() {
    let s = Scene()
    s.environment.keyWindow = s.windowA
    s.environment.mainWindow = s.windowA
    s.registry.windowDidBecomeKey(s.windowA)
    s.registry.windowWillClose(s.windowA)
    #expect(s.registry.front == nil, "clause 5.2: expected nil front, got \(String(describing: s.registry.front?.name))")
    #expect(s.registry.current() == nil, "clause 5.2/5.1: expected the closed window's entry not to be returned, got \(String(describing: s.registry.current()?.name))")
    #expect(s.registry.frontDocumentWindow(excluding: s.guide) !== s.windowA, "clause 5.2/5.3: a closed window must not be offered to tab onto")
}

// clear-clause: document-window#5.2
@Test("document-window#5.2: closing a window that isn't in front leaves the front document alone")
func closeOtherKeepsFront() {
    let s = Scene()
    s.environment.keyWindow = s.windowA
    s.registry.windowDidBecomeKey(s.windowA)
    s.registry.windowWillClose(s.windowB)
    #expect(s.registry.front === s.a, "clause 5.2: expected A still in front, got \(String(describing: s.registry.front?.name))")
}

// clear-clause: document-window#5.2
@Test("document-window#5.2: a change is published only when the front document actually changes")
func publishOnlyOnChange() {
    let s = Scene()
    let counter = ChangeCounter(s.registry.objectWillChange)
    s.environment.keyWindow = s.windowA
    s.registry.windowDidBecomeKey(s.windowA)
    let afterFirst = counter.count
    #expect(afterFirst >= 1, "clause 5.2: expected a change when A became front, got \(afterFirst) publications")
    s.registry.windowDidBecomeKey(s.windowA)
    #expect(counter.count == afterFirst, "clause 5.2: A becoming key twice expected one change, got \(counter.count - afterFirst) more publications")
    s.registry.windowWillClose(s.windowB)
    #expect(counter.count == afterFirst, "clause 5.2: closing a window that isn't front expected no change, got \(counter.count - afterFirst) more publications")
    s.registry.windowDidBecomeKey(s.windowB)
    #expect(counter.count > afterFirst, "clause 5.2: expected a change when B became front")
}

// clear-clause: document-window#5.2
@Test("document-window#5.2: objectWillChange of the registry makeRegistry returns is an ObservableObjectPublisher with no cast; one value when B becomes key")
func registryPublisherIsStandard() {
    let s = Scene()
    // Compiles only when the contract fixes the publisher type.
    let publisher: ObservableObjectPublisher = s.registry.objectWillChange
    var received = 0
    let cancellable = publisher.sink { received += 1 }
    s.environment.keyWindow = s.windowB
    s.registry.windowDidBecomeKey(s.windowB)
    #expect(received == 1, "clause 5.2: expected one value when B became key, got \(received)")
    #expect(s.registry.front === s.b, "clause 5.2: expected B in front, got \(String(describing: s.registry.front?.name))")
    s.registry.windowDidBecomeKey(s.windowB)
    #expect(received == 1, "clause 5.2: B becoming key again expected no further value, got \(received)")
    cancellable.cancel()
}

// clear-clause: document-window#5.2
@Test("document-window#5.2: a registry reached only through the contract's generic type is observable without a cast")
func registryObservableThroughContract() {
    func publisher<R: DocumentWindowRegistering>(of registry: R) -> ObservableObjectPublisher { registry.objectWillChange }
    let s = Scene()
    var received = 0
    let cancellable = publisher(of: s.registry).sink { received += 1 }
    s.environment.keyWindow = s.windowA
    s.registry.windowDidBecomeKey(s.windowA)
    s.registry.windowWillClose(s.windowA)
    #expect(received == 2, "clause 5.2: expected one value for A becoming front and one for its closing, got \(received)")
    cancellable.cancel()
}

// clear-clause: document-window#5.2
@Test("document-window#5.2: AppKit's become-key and will-close notifications drive the registry")
func notificationsDrive() async {
    let s = Scene()
    s.registry.startObservingWindows()
    s.environment.keyWindow = s.windowB
    NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: s.windowB)
    let becameFront = await eventually { s.registry.front === s.b }
    #expect(becameFront, "clause 5.2: expected B in front after didBecomeKey, got \(String(describing: s.registry.front?.name))")
    NotificationCenter.default.post(name: NSWindow.willCloseNotification, object: s.windowB)
    let cleared = await eventually { s.registry.front == nil }
    #expect(cleared, "clause 5.2: expected no front document after willClose, got \(String(describing: s.registry.front?.name))")
}

// clear-clause: document-window#5.3
@Test("document-window#5.3: the frontmost other visible registered window")
func tabTarget() {
    let s = Scene()
    let new = makeWindow()
    s.registry.register(Entry("new"), for: new)
    // front to back: [new, guide, B (hidden), A]
    s.environment.orderedWindows = [new, s.guide, s.windowB, s.windowA]
    s.environment.hidden = [ObjectIdentifier(s.windowB)]
    let target = s.registry.frontDocumentWindow(excluding: new)
    #expect(target === s.windowA, "clause 5.3: expected A, got \(target === s.guide ? "guide" : target === s.windowB ? "B" : target == nil ? "nil" : "other")")
}

// clear-clause: document-window#5.3
@Test("document-window#5.3: nil when no other visible document window exists")
func tabTargetNone() {
    let s = Scene()
    s.environment.orderedWindows = [s.guide, s.windowA]
    s.environment.hidden = [ObjectIdentifier(s.windowA)]
    #expect(s.registry.frontDocumentWindow(excluding: s.windowB) == nil, "clause 5.3: expected nil when the only document window is hidden")
    s.environment.orderedWindows = [s.windowA]
    #expect(s.registry.frontDocumentWindow(excluding: s.windowA) == nil, "clause 5.3: expected nil: the new window itself must not be returned")
}

// clear-clause: document-window#5.3
@Test("document-window#5.3: agrees with a first-match oracle over random window orders (property)")
func tabTargetProperty() {
    var rng = SeededGenerator()
    let seed = rng.seed
    let rig = RegistryRig()
    let windows = (0..<6).map { _ in makeWindow() }
    let registered = Set((0..<6).filter { $0 < 4 })   // windows 4 and 5 are not document windows
    for index in registered { rig.registry.register(Entry("w\(index)"), for: windows[index]) }
    for _ in 0..<150 {
        let order = windows.shuffled(using: &rng)
        let hidden = Set(windows.filter { _ in Bool.random(using: &rng) }.map(ObjectIdentifier.init))
        let excluded = windows.randomElement(using: &rng)!
        rig.environment.orderedWindows = order
        rig.environment.hidden = hidden
        let expected = order.first { window in
            window !== excluded && !hidden.contains(ObjectIdentifier(window)) && registered.contains(windows.firstIndex { $0 === window }!)
        }
        let actual = rig.registry.frontDocumentWindow(excluding: excluded)
        #expect(actual === expected, "clause 5.3: expected \(String(describing: expected.flatMap { w in windows.firstIndex { $0 === w } })), got \(String(describing: actual.flatMap { w in windows.firstIndex { $0 === w } })) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: document-window#5.4
@Test("document-window#5.4: focus is taken from the entry when its window becomes key")
func focusTakenAtBecomeKey() {
    let s = Scene()
    s.a.renderedPaneFocused = true
    s.environment.keyWindow = s.windowA
    s.registry.windowDidBecomeKey(s.windowA)
    #expect(s.registry.isFrontRenderedPaneFocused, "clause 5.4: expected focus true for A")
    s.b.renderedPaneFocused = false
    s.environment.keyWindow = s.windowB
    s.registry.windowDidBecomeKey(s.windowB)
    #expect(!s.registry.isFrontRenderedPaneFocused, "clause 5.4: expected focus false for B")
}

// clear-clause: document-window#5.4
@Test("document-window#5.4: the front document's rendered pane gaining and losing focus is reported")
func focusUpdates() {
    let s = Scene()
    s.environment.keyWindow = s.windowA
    s.registry.windowDidBecomeKey(s.windowA)
    #expect(!s.registry.isFrontRenderedPaneFocused, "clause 5.4: expected false at first")
    s.registry.renderedPaneFocusChanged(true, in: s.a)
    #expect(s.registry.isFrontRenderedPaneFocused, "clause 5.4: expected true after A's rendered pane gained focus")
    s.registry.renderedPaneFocusChanged(false, in: s.a)
    #expect(!s.registry.isFrontRenderedPaneFocused, "clause 5.4: expected false after A's rendered pane lost focus")
}

// clear-clause: document-window#5.4
@Test("document-window#5.4: focus changes of a document that isn't in front are ignored")
func focusFromOtherIgnored() {
    let s = Scene()
    s.a.renderedPaneFocused = true
    s.environment.keyWindow = s.windowA
    s.registry.windowDidBecomeKey(s.windowA)
    s.registry.renderedPaneFocusChanged(false, in: s.b)
    #expect(s.registry.front === s.a, "clause 5.4: expected A still in front, got \(String(describing: s.registry.front?.name))")
    #expect(s.registry.isFrontRenderedPaneFocused, "clause 5.4: B losing focus expected to leave true, got false")
    s.registry.renderedPaneFocusChanged(true, in: s.b)
    #expect(s.registry.front === s.a, "clause 5.4: B isn't current: expected A still in front, got \(String(describing: s.registry.front?.name))")
    s.registry.renderedPaneFocusChanged(false, in: s.a)
    s.registry.renderedPaneFocusChanged(true, in: s.b)
    #expect(!s.registry.isFrontRenderedPaneFocused, "clause 5.4: focus must not be reported from a document that isn't in front")
}

// clear-clause: document-window#5.4
@Test("document-window#5.4: a current document whose rendered pane gains focus becomes the front one")
func focusMakesCurrentFront() {
    let s = Scene()
    s.environment.keyWindow = s.windowA
    s.registry.windowDidBecomeKey(s.windowA)
    s.environment.keyWindow = s.windowB      // B is the current document, but no become-key was delivered
    s.registry.renderedPaneFocusChanged(true, in: s.b)
    #expect(s.registry.front === s.b, "clause 5.4: expected B to become front, got \(String(describing: s.registry.front?.name))")
    #expect(s.registry.isFrontRenderedPaneFocused, "clause 5.4: expected focus true for B")
}

// clear-clause: document-window#5.4, document-window#5.2
@Test("document-window#5.4: repeating the same focus publishes no change")
func focusNoRepublish() {
    let s = Scene()
    s.environment.keyWindow = s.windowA
    s.registry.windowDidBecomeKey(s.windowA)
    let counter = ChangeCounter(s.registry.objectWillChange)
    s.registry.renderedPaneFocusChanged(true, in: s.a)
    let afterFirst = counter.count
    #expect(afterFirst >= 1, "clause 5.4: expected a change when focus was gained")
    s.registry.renderedPaneFocusChanged(true, in: s.a)
    #expect(counter.count == afterFirst, "clause 5.2: expected no further publication, got \(counter.count - afterFirst)")
}

// clear-clause: document-window#5.5
@Test("document-window#5.5: registering a window that is already key makes its document front at once")
func registerKeyWindowIsFront() {
    let rig = RegistryRig()
    let entry = Entry("first")
    let window = makeWindow()
    rig.environment.keyWindow = window
    rig.environment.orderedWindows = [window]
    rig.registry.register(entry, for: window)
    #expect(rig.registry.front === entry, "clause 5.5: expected the already-key window's document in front, got \(String(describing: rig.registry.front?.name))")
}

// clear-clause: document-window#5.5
@Test("document-window#5.5: registering a window that isn't key leaves the front document alone")
func registerNonKeyKeepsFront() {
    let s = Scene()
    s.environment.keyWindow = s.windowA
    s.registry.windowDidBecomeKey(s.windowA)
    let other = makeWindow()
    s.registry.register(Entry("late"), for: other)
    #expect(s.registry.front === s.a, "clause 5.5: expected A still in front, got \(String(describing: s.registry.front?.name))")
}

// clear-clause: document-window#5.6
@Test("document-window#5.6: the View menu's items and order", .disabled("BACKLOG: needs a UI scenario test"))
func viewMenuOrder() {
    // Scenario: View menu with notes.md in front -> Zoom In, Zoom Out, Actual Size, divider,
    // Show or Hide Markdown Pane, Show File Path in Title, Show Status Bar, Dark Mode ▸, divider, the
    // linked-scrolling items, divider, Outline, divider, then the system's toolbar items; none repeated.
    // (The menu is composed in app/; the contract exposes only the source-pane item.)
}

/// Waits briefly for an asynchronous notification to be handled.
@MainActor
func eventually(timeout: Duration = .seconds(1), _ condition: () -> Bool) async -> Bool {
    let deadline = ContinuousClock.now + timeout
    while ContinuousClock.now < deadline {
        if condition() { return true }
        try? await Task.sleep(for: .milliseconds(10))
    }
    return condition()
}
