// swift-tools-version: 6.2
// The units of Markdown Studio, one folder per feature (see clear/rules.md). Each unit has a contract target,
// one implementation target and an audit (evidence) target. Implementations import other units' contracts only;
// the app (app/) wires implementations together.
import PackageDescription

let settings: [SwiftSetting] = [
    .defaultIsolation(MainActor.self),
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
]

let package = Package(
    name: "MarkdownStudioUnits",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "MarkdownStudioUnits", targets: ["DocumentFiles", "MarkdownFormat", "SyntaxColouring", "MarkdownEditing", "HTMLEditing", "FindReplace", "LinkedScrolling", "JSONFolding", "ViewOptions", "FilePathDisplay", "WindowPlacement", "LocalFiles", "DocumentWindow", "Help", "RenderedPane", "SourcePane"]),
    ],
    targets: [
    .target(name: "DocumentFilesContract", dependencies: [], path: "document-files/contract", swiftSettings: settings),
    .target(name: "DocumentFiles", dependencies: ["DocumentFilesContract"], path: "document-files/src", swiftSettings: settings),
    .testTarget(name: "DocumentFilesAudit", dependencies: ["DocumentFilesContract", "DocumentFiles"], path: "document-files/tests/audit", swiftSettings: settings),
    .target(name: "MarkdownFormatContract", dependencies: [], path: "markdown-format/contract", swiftSettings: settings),
    .target(name: "MarkdownFormat", dependencies: ["MarkdownFormatContract"], path: "markdown-format/src", resources: [.process("Resources")], swiftSettings: settings),
    .testTarget(name: "MarkdownFormatAudit", dependencies: ["MarkdownFormatContract", "MarkdownFormat"], path: "markdown-format/tests/audit", swiftSettings: settings),
    .target(name: "SyntaxColouringContract", dependencies: [], path: "syntax-colouring/contract", swiftSettings: settings),
    .target(name: "SyntaxColouring", dependencies: ["SyntaxColouringContract"], path: "syntax-colouring/src", resources: [.process("Resources")], swiftSettings: settings),
    .testTarget(name: "SyntaxColouringAudit", dependencies: ["SyntaxColouringContract", "SyntaxColouring"], path: "syntax-colouring/tests/audit", swiftSettings: settings),
    .target(name: "MarkdownEditingContract", dependencies: ["FindReplaceContract", "LinkedScrollingContract"], path: "markdown-editing/contract", swiftSettings: settings),
    .target(name: "MarkdownEditing", dependencies: ["MarkdownEditingContract", "FindReplaceContract", "LinkedScrollingContract"], path: "markdown-editing/src", resources: [.process("Resources")], swiftSettings: settings),
    .testTarget(name: "MarkdownEditingAudit", dependencies: ["MarkdownEditingContract", "MarkdownEditing", "FindReplaceContract", "LinkedScrollingContract", "MarkdownFormatContract", "SyntaxColouringContract", "MarkdownFormat", "SyntaxColouring"], path: "markdown-editing/tests/audit", swiftSettings: settings),
    .target(name: "HTMLEditingContract", dependencies: ["FindReplaceContract", "LinkedScrollingContract"], path: "html-editing/contract", swiftSettings: settings),
    .target(name: "HTMLEditing", dependencies: ["HTMLEditingContract", "FindReplaceContract", "LinkedScrollingContract"], path: "html-editing/src", resources: [.process("Resources")], swiftSettings: settings),
    .testTarget(name: "HTMLEditingAudit", dependencies: ["HTMLEditingContract", "HTMLEditing", "FindReplaceContract", "LinkedScrollingContract"], path: "html-editing/tests/audit", swiftSettings: settings),
    .target(name: "FindReplaceContract", dependencies: [], path: "find-replace/contract", swiftSettings: settings),
    .target(name: "FindReplace", dependencies: ["FindReplaceContract"], path: "find-replace/src", swiftSettings: settings),
    .testTarget(name: "FindReplaceAudit", dependencies: ["FindReplaceContract", "FindReplace"], path: "find-replace/tests/audit", swiftSettings: settings),
    .target(name: "LinkedScrollingContract", dependencies: [], path: "linked-scrolling/contract", swiftSettings: settings),
    .target(name: "LinkedScrolling", dependencies: ["LinkedScrollingContract"], path: "linked-scrolling/src", swiftSettings: settings),
    .testTarget(name: "LinkedScrollingAudit", dependencies: ["LinkedScrollingContract", "LinkedScrolling"], path: "linked-scrolling/tests/audit", swiftSettings: settings),
    .target(name: "JSONFoldingContract", dependencies: [], path: "json-folding/contract", swiftSettings: settings),
    .target(name: "JSONFolding", dependencies: ["JSONFoldingContract"], path: "json-folding/src", swiftSettings: settings),
    .testTarget(name: "JSONFoldingAudit", dependencies: ["JSONFoldingContract", "JSONFolding"], path: "json-folding/tests/audit", swiftSettings: settings),
    .target(name: "ViewOptionsContract", dependencies: [], path: "view-options/contract", swiftSettings: settings),
    .target(name: "ViewOptions", dependencies: ["ViewOptionsContract"], path: "view-options/src", swiftSettings: settings),
    .testTarget(name: "ViewOptionsAudit", dependencies: ["ViewOptionsContract", "ViewOptions"], path: "view-options/tests/audit", swiftSettings: settings),
    .target(name: "FilePathDisplayContract", dependencies: [], path: "file-path-display/contract", swiftSettings: settings),
    .target(name: "FilePathDisplay", dependencies: ["FilePathDisplayContract"], path: "file-path-display/src", swiftSettings: settings),
    .testTarget(name: "FilePathDisplayAudit", dependencies: ["FilePathDisplayContract", "FilePathDisplay"], path: "file-path-display/tests/audit", swiftSettings: settings),
    .target(name: "WindowPlacementContract", dependencies: [], path: "window-placement/contract", swiftSettings: settings),
    .target(name: "WindowPlacement", dependencies: ["WindowPlacementContract"], path: "window-placement/src", swiftSettings: settings),
    .testTarget(name: "WindowPlacementAudit", dependencies: ["WindowPlacementContract", "WindowPlacement"], path: "window-placement/tests/audit", swiftSettings: settings),
    .target(name: "LocalFilesContract", dependencies: [], path: "local-files/contract", swiftSettings: settings),
    .target(name: "LocalFiles", dependencies: ["LocalFilesContract"], path: "local-files/src", swiftSettings: settings),
    .testTarget(name: "LocalFilesAudit", dependencies: ["LocalFilesContract", "LocalFiles"], path: "local-files/tests/audit", swiftSettings: settings),
    .target(name: "DocumentWindowContract", dependencies: [], path: "document-window/contract", swiftSettings: settings),
    .target(name: "DocumentWindow", dependencies: ["DocumentWindowContract"], path: "document-window/src", swiftSettings: settings),
    .testTarget(name: "DocumentWindowAudit", dependencies: ["DocumentWindowContract", "DocumentWindow"], path: "document-window/tests/audit", swiftSettings: settings),
    .target(name: "HelpContract", dependencies: [], path: "help/contract", swiftSettings: settings),
    .target(name: "Help", dependencies: ["HelpContract"], path: "help/src", swiftSettings: settings),
    .testTarget(name: "HelpAudit", dependencies: ["HelpContract", "Help"], path: "help/tests/audit", swiftSettings: settings),
    .target(name: "RenderedPaneContract", dependencies: ["FindReplaceContract", "LinkedScrollingContract", "LocalFilesContract", "MarkdownEditingContract", "HTMLEditingContract"], path: "rendered-pane/contract", swiftSettings: settings),
    .target(name: "RenderedPane", dependencies: ["RenderedPaneContract", "FindReplaceContract", "LinkedScrollingContract", "LocalFilesContract", "MarkdownEditingContract", "HTMLEditingContract"], path: "rendered-pane/src", swiftSettings: settings),
    .testTarget(name: "RenderedPaneAudit", dependencies: ["RenderedPaneContract", "RenderedPane", "FindReplaceContract", "LinkedScrollingContract", "LocalFilesContract", "MarkdownEditingContract", "HTMLEditingContract", "MarkdownFormatContract", "SyntaxColouringContract", "MarkdownEditing", "MarkdownFormat", "SyntaxColouring", "HTMLEditing", "FindReplace", "LinkedScrolling", "LocalFiles"], path: "rendered-pane/tests/audit", swiftSettings: settings),
    .target(name: "SourcePaneContract", dependencies: ["FindReplaceContract", "LinkedScrollingContract", "SyntaxColouringContract", "JSONFoldingContract"], path: "source-pane/contract", swiftSettings: settings),
    .target(name: "SourcePane", dependencies: ["SourcePaneContract", "FindReplaceContract", "LinkedScrollingContract", "SyntaxColouringContract", "JSONFoldingContract"], path: "source-pane/src", swiftSettings: settings),
    .testTarget(name: "SourcePaneAudit", dependencies: ["SourcePaneContract", "SourcePane", "FindReplaceContract", "LinkedScrollingContract", "SyntaxColouringContract", "JSONFoldingContract", "FindReplace", "LinkedScrolling", "SyntaxColouring", "JSONFolding"], path: "source-pane/tests/audit", swiftSettings: settings),
    ]
)
