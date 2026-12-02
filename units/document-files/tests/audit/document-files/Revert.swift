import Testing
import Foundation
import DocumentFilesContract
import DocumentFiles

private func makeModel(opened: String? = nil, current: String? = nil, hasFile: Bool = false, unsaved: Bool = false) -> (any DocumentRevertModel, FakeRevertHost) {
    let host = FakeRevertHost(text: current ?? opened ?? "", hasFile: hasFile, hasUnsavedChanges: unsaved)
    let model = Unit.makeRevertModel(host: host)
    if let opened { model.documentDidOpen(with: opened) }
    return (model, host)
}

// MARK: - 5.1 Recording the opened text

// clear-clause: document-files#5.1
@Test("document-files#5.1: documentDidOpen(\"a\") then (\"b\") leaves openedText \"a\"")
func openedTextFirstCallWins() {
    let (model, _) = makeModel()
    #expect(model.openedText == nil, "clause 5.1: before documentDidOpen expected nil, got \(String(describing: model.openedText))")
    model.documentDidOpen(with: "a")
    model.documentDidOpen(with: "b")
    #expect(model.openedText == "a", "clause 5.1: expected a, got \(String(describing: model.openedText))")
}

// clear-clause: document-files#5.1
@Test("document-files#5.1: an empty opened text is a recorded text, and later calls don't replace it")
func openedTextEmptyIsRecorded() {
    let (model, _) = makeModel()
    model.documentDidOpen(with: "")
    model.documentDidOpen(with: "x")
    #expect(model.openedText == "", "clause 5.1: expected the empty text to stay recorded, got \(String(describing: model.openedText))")
}

// clear-clause: document-files#5.1
@Test("document-files#5.1: editing, saving and reverting never change the recorded text")
func openedTextNotUpdatedBySave() async {
    let (model, host) = makeModel(opened: "a", hasFile: true)
    host.text = "ab"
    host.hasUnsavedChanges = true
    // A save: the document now has no unsaved changes and the app calls documentDidOpen again as the tab re-shows.
    host.hasUnsavedChanges = false
    model.documentDidOpen(with: host.currentText())
    #expect(model.openedText == "a", "clause 5.1: a save must not update the recorded text, got \(String(describing: model.openedText))")
    host.confirmResult = true
    _ = await model.revertToLastOpened()
    #expect(model.openedText == "a", "clause 5.1: reverting must not change the recorded text, got \(String(describing: model.openedText))")
}

// clear-clause: document-files#5.1
@Test("document-files#5.1: each tab keeps its own recorded text")
func openedTextPerTab() {
    let (first, firstHost) = makeModel(opened: "tab one")
    let (second, secondHost) = makeModel(opened: "tab two")
    firstHost.text = "edited one"
    secondHost.text = "edited two"
    #expect(first.openedText == "tab one", "clause 5.1: first tab expected 'tab one', got \(String(describing: first.openedText))")
    #expect(second.openedText == "tab two", "clause 5.1: second tab expected 'tab two', got \(String(describing: second.openedText))")
    #expect(first.canRevertToLastOpened && second.canRevertToLastOpened, "clause 5.1: both tabs have changes")
}

// MARK: - 5.2 Availability of Revert to Last Opened

// clear-clause: document-files#5.2
@Test("document-files#5.2: opened \"a\", current \"ab\": Revert to Last Opened is available")
func canRevertWhenChanged() {
    let (model, _) = makeModel(opened: "a", current: "ab")
    #expect(model.canRevertToLastOpened, "clause 5.2: expected available")
    #expect(model.hasChanges(in: "ab"), "clause 5.2: hasChanges(in: \"ab\") expected true")
}

// clear-clause: document-files#5.2
@Test("document-files#5.2: opened \"a\", edited then back to \"a\": not available")
func cannotRevertWhenBackToOpened() {
    let (model, host) = makeModel(opened: "a")
    host.text = "ab"
    #expect(model.canRevertToLastOpened, "clause 5.2: expected available after the edit")
    host.text = "a"
    #expect(!model.canRevertToLastOpened, "clause 5.2: expected unavailable once the text is back to what was opened")
    #expect(!model.hasChanges(in: "a"), "clause 5.2: hasChanges(in: \"a\") expected false")
}

// clear-clause: document-files#5.2
@Test("document-files#5.2: nothing recorded: not available, even with text")
func cannotRevertBeforeRecording() {
    let (model, _) = makeModel(current: "some text")
    #expect(model.openedText == nil)
    #expect(!model.canRevertToLastOpened, "clause 5.2: expected unavailable before a text is recorded")
}

// clear-clause: document-files#5.2
@Test("document-files#5.2: whitespace and line-ending differences count as changes")
func revertAvailableForWhitespaceChanges() {
    let cases: [(String, String)] = [("a", "a\n"), ("a\n", "a"), ("a\r\nb", "a\nb"), ("a", " a"), ("", " "), ("a b", "a  b"), ("a", "a\t")]
    for (opened, current) in cases {
        let (model, _) = makeModel(opened: opened, current: current)
        #expect(model.canRevertToLastOpened, "clause 5.2: opened \(opened.debugDescription), current \(current.debugDescription): expected available")
        #expect(model.hasChanges(in: current), "clause 5.2: hasChanges(in: \(current.debugDescription)) after opening \(opened.debugDescription) expected true")
    }
}

// clear-clause: document-files#5.2, document-files#7.1
@Test("document-files#5.2: property: available exactly when a text is recorded and the current text differs")
func canRevertProperty() {
    var rng = AuditSeed.generator(salt: 52)
    // Texts from a pool with no canonically-equivalent pairs, so String equality and scalar equality agree.
    let pieces = ["a", "b", " ", "\n", "\r\n", "\t", "🎉", "中", "é", "z"]
    func text() -> String { (0 ..< Int.random(in: 0 ... 6, using: &rng)).map { _ in pieces.randomElement(using: &rng)! }.joined() }
    for iteration in 0 ..< 300 {
        let opened = text()
        let current = Bool.random(using: &rng) ? opened : text()
        let (model, host) = makeModel(opened: opened, current: current)
        let expected = scalarValues(opened) != scalarValues(current)
        #expect(model.canRevertToLastOpened == expected, "clause 5.2: iteration \(iteration): opened \(opened.debugDescription), current \(current.debugDescription): expected \(expected). \(AuditSeed.note)")
        #expect(model.hasChanges(in: current) == expected, "clause 7.1: iteration \(iteration): hasChanges expected \(expected). \(AuditSeed.note)")
        host.text = opened
        #expect(!model.canRevertToLastOpened, "clause 5.2: iteration \(iteration): back to the opened text expected unavailable. \(AuditSeed.note)")
    }
}

// MARK: - 5.3 Reverting to the last opened text

// clear-clause: document-files#5.3
@Test("document-files#5.3: confirmation texts are the stated message, information and buttons")
func confirmationTexts() {
    #expect(DocumentRevertText.confirmMessage == "Revert to the version you opened?", "clause 5.3: message, got \(DocumentRevertText.confirmMessage)")
    #expect(DocumentRevertText.confirmInformative == "All changes made since this document was opened in this tab are removed. You can undo this with Edit ▸ Undo.", "clause 5.3: information, got \(DocumentRevertText.confirmInformative)")
    #expect(DocumentRevertText.confirmButton == "Revert", "clause 5.3: button, got \(DocumentRevertText.confirmButton)")
    #expect(DocumentRevertText.cancelButton == "Cancel", "clause 5.3: button, got \(DocumentRevertText.cancelButton)")
}

// clear-clause: document-files#5.3
@Test("document-files#5.3: opened \"a\", current \"abc\", confirmed: text \"a\", outcome reverted; Undo gives \"abc\"")
func revertConfirmed() async {
    let (model, host) = makeModel(opened: "a", current: "abc")
    host.confirmResult = true
    let outcome = await model.revertToLastOpened()
    #expect(outcome == .reverted, "clause 5.3: expected reverted, got \(outcome)")
    #expect(host.text == "a", "clause 5.3: expected text a, got \(host.text)")
    #expect(host.replaceCount == 1, "clause 5.3: expected one change (one undo step), got \(host.replaceCount)")
    host.undo()
    #expect(host.text == "abc", "clause 5.3: Undo expected abc, got \(host.text)")
    #expect(host.confirmCount == 1, "clause 5.3: expected one confirmation, got \(host.confirmCount)")
}

// clear-clause: document-files#5.3
@Test("document-files#5.3: opened \"a\", current \"abc\", cancelled: text \"abc\", outcome cancelled")
func revertCancelled() async {
    let (model, host) = makeModel(opened: "a", current: "abc")
    host.confirmResult = false
    let outcome = await model.revertToLastOpened()
    #expect(outcome == .cancelled, "clause 5.3: expected cancelled, got \(outcome)")
    #expect(host.text == "abc", "clause 5.3: expected text abc, got \(host.text)")
    #expect(host.replaceCount == 0, "clause 5.3: a cancelled revert must not change the text, got \(host.replaceCount) changes")
    #expect(model.openedText == "a" && model.canRevertToLastOpened, "clause 5.3: after Cancel the revert is still available")
}

// clear-clause: document-files#5.3
@Test("document-files#5.3: the text is not changed until the confirmation has been answered")
func revertAsksFirst() async {
    let (model, host) = makeModel(opened: "a", current: "abc")
    _ = await model.revertToLastOpened()
    #expect(host.confirmCount == 1, "clause 5.3: expected the confirmation to be asked, got \(host.confirmCount)")
    #expect(host.textAtConfirm == "abc", "clause 5.3: the text was already changed when asking: \(String(describing: host.textAtConfirm))")
    #expect(host.replaceCountAtConfirm == 0, "clause 5.3: the text was replaced before the confirmation: \(String(describing: host.replaceCountAtConfirm))")
}

// clear-clause: document-files#5.3
@Test("document-files#5.3: reverting to an empty opened text, and from an empty text, works as one undoable change")
func revertEmptyEdges() async {
    let (model, host) = makeModel(opened: "", current: "typed")
    #expect(await model.revertToLastOpened() == .reverted, "clause 5.3: expected reverted to empty")
    #expect(host.text == "", "clause 5.3: expected empty text, got \(host.text.debugDescription)")
    host.undo()
    #expect(host.text == "typed", "clause 5.3: Undo expected typed, got \(host.text)")
    let (second, secondHost) = makeModel(opened: "was here", current: "")
    #expect(await second.revertToLastOpened() == .reverted, "clause 5.3: expected reverted from empty")
    #expect(secondHost.text == "was here", "clause 5.3: expected the opened text, got \(secondHost.text)")
}

// clear-clause: document-files#5.3, document-files#5.2
@Test("document-files#5.3: after a revert it is no longer available, and a second request is unavailable")
func revertTwice() async {
    let (model, host) = makeModel(opened: "a", current: "abc")
    #expect(await model.revertToLastOpened() == .reverted)
    #expect(!model.canRevertToLastOpened, "clause 5.2: expected unavailable after reverting")
    let again = await model.revertToLastOpened()
    #expect(again == .unavailable, "clause 5.3: expected unavailable, got \(again)")
    #expect(host.replaceCount == 1 && host.confirmCount == 1, "clause 5.3: the second request must do nothing: replace \(host.replaceCount), confirm \(host.confirmCount)")
}

// MARK: - 5.4 The File menu item

// clear-clause: document-files#5.4
@Test("document-files#5.4: front tab unchanged since opening: outcome unavailable, no sheet, nothing changed")
func revertUnavailableWhenUnchanged() async {
    let (model, host) = makeModel(opened: "a", current: "a")
    let outcome = await model.revertToLastOpened()
    #expect(outcome == .unavailable, "clause 5.4: expected unavailable, got \(outcome)")
    #expect(host.confirmCount == 0, "clause 5.4: no sheet expected, got \(host.confirmCount) confirmations")
    #expect(host.replaceCount == 0 && host.text == "a", "clause 5.4: nothing may change, got text \(host.text)")
}

// clear-clause: document-files#5.4
@Test("document-files#5.4: nothing recorded: outcome unavailable, no sheet, nothing changed")
func revertUnavailableWhenNothingRecorded() async {
    let (model, host) = makeModel(current: "text")
    let outcome = await model.revertToLastOpened()
    #expect(outcome == .unavailable, "clause 5.4: expected unavailable, got \(outcome)")
    #expect(host.confirmCount == 0 && host.replaceCount == 0 && host.text == "text", "clause 5.4: nothing may happen: confirm \(host.confirmCount), replace \(host.replaceCount)")
}

// clear-clause: document-files#5.4
@Test("document-files#5.4: a changed tab gets the confirmation whatever the status bar shows (the model has no status bar input)")
func revertIndependentOfStatusBar() async {
    let (model, host) = makeModel(opened: "a", current: "ab")
    host.confirmResult = false
    let outcome = await model.revertToLastOpened()
    #expect(outcome == .cancelled && host.confirmCount == 1, "clause 5.4: expected the confirmation of 5.3, got \(outcome) with \(host.confirmCount) confirmations")
}

// clear-clause: document-files#5.4
@Test("document-files#5.4: File ▸ Revert to Last Opened… (⌥⌘Z) follows the Save items, beeps when unavailable", .disabled("BACKLOG: needs a UI scenario test"))
func fileMenuItem() {
    // Contract text: DocumentRevertText.fileMenuItem and fileMenuKey are constants (checked below), but the menu's
    // position after the Save items, the ⌥⌘ modifiers, the beep, and acting on the front tab can only be seen in
    // the running app. Scenario: unchanged front tab, ⌥⌘Z: a beep and no sheet. Changed front tab with the
    // status bar hidden, ⌥⌘Z: the confirmation sheet. No document window in front: a beep.
}

// clear-clause: document-files#5.4
@Test("document-files#5.4: the File menu item's title and key")
func fileMenuConstants() {
    #expect(DocumentRevertText.fileMenuItem == "Revert to Last Opened…", "clause 5.4: title, got \(DocumentRevertText.fileMenuItem)")
    #expect(DocumentRevertText.fileMenuKey == "z", "clause 5.4: key, got \(DocumentRevertText.fileMenuKey)")
}

// MARK: - 6.1 Revert to Last Saved

// clear-clause: document-files#6.1
@Test("document-files#6.1: available only while the document has a file and unsaved changes")
func canRevertToLastSaved() {
    for (hasFile, unsaved) in [(true, true), (true, false), (false, true), (false, false)] {
        let (model, _) = makeModel(opened: "a", current: "ab", hasFile: hasFile, unsaved: unsaved)
        let expected = hasFile && unsaved
        #expect(model.canRevertToLastSaved == expected, "clause 6.1: hasFile \(hasFile), unsaved \(unsaved): expected \(expected), got \(model.canRevertToLastSaved)")
    }
}

// clear-clause: document-files#6.1
@Test("document-files#6.1: an untitled document with text is not available; availability follows the host's changes")
func canRevertToLastSavedFollowsHost() {
    let (model, host) = makeModel(opened: "", current: "typed text", hasFile: false, unsaved: true)
    #expect(!model.canRevertToLastSaved, "clause 6.1: untitled document with text expected unavailable")
    host.hasFile = true
    #expect(model.canRevertToLastSaved, "clause 6.1: expected available once it has a file and unsaved changes")
    host.hasUnsavedChanges = false
    #expect(!model.canRevertToLastSaved, "clause 6.1: expected unavailable after saving")
}

// clear-clause: document-files#6.1
@Test("document-files#6.1: choosing it runs the system's Revert To Saved, once, without asking again itself")
func revertToLastSavedRunsStandardCommand() {
    let (model, host) = makeModel(opened: "a", current: "ab", hasFile: true, unsaved: true)
    model.revertToLastSaved()
    #expect(host.revertToSavedCount == 1, "clause 6.1: expected Revert To Saved once, got \(host.revertToSavedCount)")
    #expect(host.confirmCount == 0, "clause 6.1: the system asks for confirmation itself; our sheet must not appear, got \(host.confirmCount)")
    #expect(host.replaceCount == 0, "clause 6.1: the model must not change the text itself, got \(host.replaceCount)")
    #expect(host.browseVersionsCount == 0, "clause 6.1: browseVersions must not run")
}

// MARK: - 6.2 Browse All Versions

// clear-clause: document-files#6.2
@Test("document-files#6.2: available while the document has a file, even unchanged since saving; not for an untitled document")
func canBrowseVersions() {
    let (saved, _) = makeModel(opened: "a", current: "a", hasFile: true, unsaved: false)
    #expect(saved.canBrowseVersions, "clause 6.2: notes.md unchanged since saving expected available")
    let (changed, _) = makeModel(opened: "a", current: "ab", hasFile: true, unsaved: true)
    #expect(changed.canBrowseVersions, "clause 6.2: a file with unsaved changes expected available")
    let (untitled, host) = makeModel(opened: "", current: "text", hasFile: false, unsaved: true)
    #expect(!untitled.canBrowseVersions, "clause 6.2: untitled expected unavailable")
    host.hasFile = true
    #expect(untitled.canBrowseVersions, "clause 6.2: expected available once saved to a file")
}

// clear-clause: document-files#6.2
@Test("document-files#6.2: choosing it opens the standard version browser, once")
func browseVersionsOpensBrowser() {
    let (model, host) = makeModel(opened: "a", current: "a", hasFile: true, unsaved: false)
    model.browseVersions()
    #expect(host.browseVersionsCount == 1, "clause 6.2: expected the version browser once, got \(host.browseVersionsCount)")
    #expect(host.revertToSavedCount == 0 && host.replaceCount == 0 && host.confirmCount == 0, "clause 6.2: nothing else may happen")
}

// MARK: - 7 The status bar's Revert menu

// clear-clause: document-files#7.1
@Test("document-files#7.1: open \"a\": no Revert menu; type \"b\": menu; delete \"b\": no menu")
func statusBarMenuVisibility() {
    let (model, host) = makeModel(opened: "a")
    #expect(!model.hasChanges(in: host.text), "clause 7.1: just opened expected no menu")
    host.text = "ab"
    #expect(model.hasChanges(in: host.text), "clause 7.1: after typing expected the menu")
    host.text = "a"
    #expect(!model.hasChanges(in: host.text), "clause 7.1: back to the opened text expected no menu")
}

// clear-clause: document-files#7.1
@Test("document-files#7.1: the status bar shows the Revert menu at its right end only while the text differs", .disabled("BACKLOG: needs a UI scenario test"))
func statusBarShowsMenu() {
    // The decision (hasChanges(in:)) is tested above. That the status bar draws the menu at its right end while
    // true, and removes it otherwise, can only be seen in the running app (makeRevertMenu returns an AnyView).
}

// clear-clause: document-files#7.2
@Test("document-files#7.2: the menu's label, symbol, help tag and item titles")
func revertMenuTexts() {
    #expect(DocumentRevertText.menuTitle == "Revert", "clause 7.2: label, got \(DocumentRevertText.menuTitle)")
    #expect(DocumentRevertText.menuSymbol == "clock.arrow.circlepath", "clause 7.2: symbol, got \(DocumentRevertText.menuSymbol)")
    #expect(DocumentRevertText.menuHelp == "Revert this document to how it was when opened or last saved, or browse earlier versions", "clause 7.2: help, got \(DocumentRevertText.menuHelp)")
    #expect(DocumentRevertText.revertToLastOpened == "Revert to Last Opened", "clause 7.2: item 1, got \(DocumentRevertText.revertToLastOpened)")
    #expect(DocumentRevertText.revertToLastSaved == "Revert to Last Saved", "clause 7.2: item 2, got \(DocumentRevertText.revertToLastSaved)")
    #expect(DocumentRevertText.browseAllVersions == "Browse All Versions…", "clause 7.2: item 3, got \(DocumentRevertText.browseAllVersions)")
}

// clear-clause: document-files#7.2
@Test("document-files#7.2: an untitled document changed since it opened: only Revert to Last Opened is enabled")
func revertMenuEnabledStatesUntitled() {
    let (model, _) = makeModel(opened: "", current: "typed", hasFile: false, unsaved: true)
    #expect(model.canRevertToLastOpened, "clause 7.2: Revert to Last Opened expected enabled")
    #expect(!model.canRevertToLastSaved, "clause 7.2: Revert to Last Saved expected disabled")
    #expect(!model.canBrowseVersions, "clause 7.2: Browse All Versions… expected disabled")
}

// clear-clause: document-files#7.2
@Test("document-files#7.2: each item's availability is worked out again whenever the text changes")
func revertMenuEnabledStatesFollowText() {
    let (model, host) = makeModel(opened: "a", current: "a", hasFile: true, unsaved: false)
    #expect(!model.canRevertToLastOpened && !model.canRevertToLastSaved && model.canBrowseVersions, "clause 7.2: unchanged saved document: only Browse enabled")
    host.text = "ab"
    host.hasUnsavedChanges = true
    #expect(model.canRevertToLastOpened && model.canRevertToLastSaved && model.canBrowseVersions, "clause 7.2: after an edit all three enabled")
    host.text = "a"
    host.hasUnsavedChanges = false
    #expect(!model.canRevertToLastOpened && !model.canRevertToLastSaved && model.canBrowseVersions, "clause 7.2: back to unchanged: an item must not stay enabled after it stops being available")
}

// clear-clause: document-files#7.2
@Test("document-files#7.2: the Revert menu holds Revert to Last Opened, Revert to Last Saved, a divider, Browse All Versions…, enabled as the model says", .disabled("BACKLOG: needs a UI scenario test"))
func revertMenuLayout() {
    // makeRevertMenu(model:text:) returns an AnyView, so its label, symbol, help tag, item order, the divider and
    // each item's enabled state can only be checked in the running app. Scenario: an untitled document changed since
    // it opened shows Revert with Revert to Last Opened enabled and the other two disabled.
}

// MARK: - 5.5 Revert to Last Opened when the tab has no window

/// A host whose tab has no window. What it does when asked is the host's own business (the app shows an
/// application-modal alert); through the contract the model sees only `confirmRevertToLastOpened()`'s answer.
private final class WindowlessRevertHost: DocumentRevertHost {
    var text: String
    var answer: Bool
    private(set) var confirmCount = 0
    private(set) var replaceCount = 0
    private(set) var textAtConfirm: String?
    private(set) var undoStack: [String] = []
    var hasFile = false
    var hasUnsavedChanges = true
    var hasWindow: Bool { false }

    init(text: String, answer: Bool) {
        self.text = text
        self.answer = answer
    }

    func currentText() -> String { text }
    func replaceText(with newText: String) {
        undoStack.append(text)
        text = newText
        replaceCount += 1
    }
    func confirmRevertToLastOpened() async -> Bool {
        confirmCount += 1
        textAtConfirm = text
        await Task.yield()
        return answer
    }
    func revertToSaved() {}
    func browseVersions() {}
}

// clear-clause: document-files#5.5, document-files#5.3
@Test("document-files#5.5: opened \"a\", current \"abc\", no window, Revert chosen: asked once, text \"a\", outcome reverted, undoable")
func windowlessRevertConfirmed() async {
    let host = WindowlessRevertHost(text: "abc", answer: true)
    let model = Unit.makeRevertModel(host: host)
    model.documentDidOpen(with: "a")
    let outcome = await model.revertToLastOpened()
    #expect(outcome == .reverted, "clause 5.5: expected reverted, got \(outcome)")
    #expect(host.text == "a", "clause 5.5: expected text a, got \(host.text)")
    #expect(host.confirmCount == 1, "clause 5.5: expected one confirmation, got \(host.confirmCount)")
    #expect(host.textAtConfirm == "abc", "clause 5.5: must not revert before asking, text at the question was \(String(describing: host.textAtConfirm))")
    #expect(host.replaceCount == 1, "clause 5.5: expected one change, got \(host.replaceCount)")
}

// clear-clause: document-files#5.5, document-files#5.3
@Test("document-files#5.5: opened \"a\", current \"abc\", no window, Cancel chosen: text \"abc\", outcome cancelled (not treated as Cancel without asking)")
func windowlessRevertCancelled() async {
    let host = WindowlessRevertHost(text: "abc", answer: false)
    let model = Unit.makeRevertModel(host: host)
    model.documentDidOpen(with: "a")
    let outcome = await model.revertToLastOpened()
    #expect(outcome == .cancelled, "clause 5.5: expected cancelled, got \(outcome)")
    #expect(host.text == "abc", "clause 5.5: expected text abc, got \(host.text)")
    #expect(host.confirmCount == 1, "clause 5.5: the question must still be asked with no window, got \(host.confirmCount) confirmations")
    #expect(host.replaceCount == 0, "clause 5.5: a cancelled revert must not change the text, got \(host.replaceCount) changes")
}

// clear-clause: document-files#5.5
@Test("document-files#5.5: the confirmation shown with no window is an application-modal alert with the message, text and buttons of 5.3", .disabled("BACKLOG: needs a UI scenario test"))
func windowlessConfirmationIsAppModalAlert() {
    // Tier 2 BACKLOG, reason: whether the host shows an application-modal alert (not a sheet) when the tab has no
    // window is behaviour of `app/DocumentRevertHostAdapter`, which the contract names only in a doc comment on
    // `DocumentRevertHost.confirmRevertToLastOpened()`. A test can't see which kind of dialog was run, and the
    // model-level end states (Revert and Cancel with no window) are checked above. Scenario: open a document,
    // type, close its window while the tab's document lives on (or a host with no window), choose Revert to Last
    // Opened: an NSAlert runs modally with message "Revert to the version you opened?", the text of 5.3 and
    // buttons Revert and Cancel; Revert gives "a", Cancel keeps "abc".
}
