// clear-implements: json-folding#2.5
import SwiftUI
import JSONFoldingContract

/// JSON folding: the view-free fold model, the folding controller the source pane attaches, and the
/// Fold All / Unfold All buttons for a JSON file's pane header.
public enum JSONFoldingUnit: JSONFoldingEntryPoint {
    public static func makeFolding() -> any JSONFoldingControlling {
        JSONFolding(model: JSONFoldModel(text: ""))
    }

    public static func makeFolding(model: any JSONFoldModelling) -> any JSONFoldingControlling {
        JSONFolding(model: model)
    }

    public static func makeFoldModel(text: String) -> any JSONFoldModelling {
        JSONFoldModel(text: text)
    }

    public static func makeHeaderButtons(folding: any JSONFoldingControlling) -> AnyView {
        AnyView(JSONFoldingButtons(folding: folding))
    }
}

/// Fold All and Unfold All, shown in a JSON file's pane header.
struct JSONFoldingButtons: View {
    let folding: any JSONFoldingControlling

    var body: some View {
        HStack(spacing: 2) {
            Button(JSONFoldingHeaderButtons.foldAllTitle, systemImage: JSONFoldingHeaderButtons.foldAllSymbolName) {
                folding.foldAll()
            }
            .help(JSONFoldingHeaderButtons.foldAllHelp)
            Button(JSONFoldingHeaderButtons.unfoldAllTitle, systemImage: JSONFoldingHeaderButtons.unfoldAllSymbolName) {
                folding.unfoldAll()
            }
            .help(JSONFoldingHeaderButtons.unfoldAllHelp)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
        .padding(.trailing, 6)
    }
}
