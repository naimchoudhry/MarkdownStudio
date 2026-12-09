// clear-implements: html-pages#1.2
// clear-implements: local-files#3.2
// clear-implements: local-files#3.3
// clear-implements: outline-folding#2.6
// clear-implements: outline-folding#2.8
// clear-implements: rendered-editing#3.1
// clear-implements: rendered-editing#3.8
// clear-implements: rendered-editing#5.5
// clear-implements: rendered-editing#5.6
// clear-implements: rendered-editing#5.13
// clear-implements: rendered-editing#10.2
// clear-implements: rendered-editing#10.3
import Foundation
import Observation
import RenderedPaneContract
import MarkdownEditingContract

extension FormattingState {
    /// The formatting state the page posted (the Markdown and HTML editors post the same keys).
    init(_ state: MarkdownEditorState) {
        let list: ListKind = switch state.list {
        case "bullet": .bullet
        case "ordered": .ordered
        default: .none
        }
        self.init(
            focused: state.focused, bold: state.bold, italic: state.italic, strikethrough: state.strikethrough,
            inlineCode: state.code, textStyle: TextStyle(rawValue: state.block) ?? .body, quote: state.quote, list: list,
            bulletStyle: list == .bullet ? BulletStyle(rawValue: state.marker) ?? .disc : nil, task: state.task,
            link: state.link, outline: OutlineState(rawValue: state.outline) ?? .foldedByHand
        )
    }
}

extension EditorCommand {
    /// The `editorCommand(name, value)` call in the page.
    var invocation: (name: String, value: String) {
        switch self {
        case .bold: (MarkdownEditorCommand.bold.rawValue, "")
        case .italic: (MarkdownEditorCommand.italic.rawValue, "")
        case .strikethrough: (MarkdownEditorCommand.strikethrough.rawValue, "")
        case .inlineCode: (MarkdownEditorCommand.code.rawValue, "")
        case .textStyle(let style): (MarkdownEditorCommand.block.rawValue, style.rawValue)
        case .bullets(let style): (MarkdownEditorCommand.list.rawValue, style.rawValue)
        case .numberedList: (MarkdownEditorCommand.list.rawValue, MarkdownListValue.ordered.rawValue)
        case .checklist: (MarkdownEditorCommand.list.rawValue, MarkdownListValue.task.rawValue)
        case .removeList: (MarkdownEditorCommand.list.rawValue, MarkdownListValue.none.rawValue)
        case .quote: (MarkdownEditorCommand.quote.rawValue, "")
        case .link(let url): (MarkdownEditorCommand.link.rawValue, url)
        case .horizontalRule: (MarkdownEditorCommand.rule.rawValue, "")
        case .clearFormatting: (MarkdownEditorCommand.clear.rawValue, "")
        case .outline(let choice): (MarkdownEditorCommand.outline.rawValue, String(choice.rawValue))
        case .collapseAllSections: (MarkdownEditorCommand.outline.rawValue, MarkdownOutlineValue.collapseAll.rawValue)
        }
    }

    /// Commands that only change what's shown, so they shouldn't take focus from the source pane.
    var isViewOnly: Bool {
        switch self {
        case .outline, .collapseAllSections: true
        default: false
        }
    }
}

/// Connects the formatting toolbar and Format menu to a document's rendered view.
@Observable
final class EditorController: EditorControlling {
    var formattingState = FormattingState()
    /// Shows the link editor popover in the toolbar.
    var isEditingLink = false
    /// Shows the bar offering access to images next to the document.
    var isImageAccessNeeded = false
    /// HTML documents only: runs the page's own scripts, showing it as a browser would. The page can't be edited
    /// in the rendered pane meanwhile, since its scripts may change it.
    var runsScripts = false
    /// The rendered editor, attached by the pane once it's made.
    @ObservationIgnored weak var editor: (any RenderedEditorCommanding)?

    func perform(_ command: EditorCommand) {
        editor?.run(command)
    }

    func toggleBulletList() {
        perform(formattingState.list == .bullet ? .removeList : .bullets(.disc))
    }

    func toggleNumberedList() {
        perform(formattingState.list == .ordered ? .removeList : .numberedList)
    }
}
