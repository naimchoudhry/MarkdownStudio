// clear-implements: syntax-colouring#1.9
import Foundation
import SyntaxColouringContract

/// The syntax colouring unit: the tokenizer script for the rendered page, and a tokenizer running the same
/// script for the source pane, so both panes colour the same code alike.
public enum SyntaxColouringUnit: SyntaxColouringEntryPoint {
    public static var tokenizerScriptSource: String { SyntaxScript.source }

    public static func makeTokenizer() -> any SyntaxTokenizing {
        JavaScriptSyntaxTokenizer(mainActorTokenizer: MainActorSyntaxTokenizer(script: SyntaxScript.source),
                                  backgroundTokenizer: BackgroundSyntaxTokenizer(script: SyntaxScript.source))
    }
}
