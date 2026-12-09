// clear-implements: html-pages#1.3
// clear-implements: web-content-safety#1.3
import Foundation
import HTMLEditingContract

/// The HTML page editor: `htmleditor.js`, installed by the rendered pane in its own content world.
public enum HTMLEditingUnit: HTMLEditingEntryPoint {
    public static var editingScriptSource: String {
        guard let url = Bundle.module.url(forResource: "htmleditor", withExtension: "js"),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        return text
    }
}
