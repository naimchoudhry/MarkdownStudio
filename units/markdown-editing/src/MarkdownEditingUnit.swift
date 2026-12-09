// clear-implements: rendered-editing#1.1
// clear-implements: rendered-editing#1.7
import Foundation
import MarkdownEditingContract

/// The Markdown editor page: `editor.html` with its scripts inlined, so the page needs no other files.
public enum MarkdownEditingUnit: MarkdownEditingEntryPoint {
    public static var editorScriptSource: String {
        resource("editor", "js")
    }

    public static func editorPageHTML(converterScript: String, tokenizerScript: String) -> String {
        resource("editor", "html")
            .replacingOccurrences(of: "/* MARKDOWN_STUDIO_CONVERTER_SCRIPT */", with: inlined(converterScript))
            .replacingOccurrences(of: "/* MARKDOWN_STUDIO_TOKENIZER_SCRIPT */", with: inlined(tokenizerScript))
            .replacingOccurrences(of: "/* MARKDOWN_STUDIO_EDITOR_SCRIPT */", with: inlined(editorScriptSource))
    }

    /// A script's text as the content of a `<script>` element, which ends at the first `</script`.
    private static func inlined(_ script: String) -> String {
        script.replacingOccurrences(of: "</script", with: "<\\/script")
    }

    private static func resource(_ name: String, _ ext: String) -> String {
        guard let url = Bundle.module.url(forResource: name, withExtension: ext),
              let text = try? String(contentsOf: url, encoding: .utf8) else { return "" }
        return text
    }
}
