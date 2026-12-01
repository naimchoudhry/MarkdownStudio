import AppKit
import Testing
import JSONFolding
import JSONFoldingContract

/// Builder checks of the fold model against the spec's examples (not evidence).
@MainActor
struct FoldModelTests {
    static let t1 = "{\n  \"a\": [\n    1,\n    2\n  ],\n  \"b\": {\"c\": 1}\n}"

    @Test func blocks() {
        #expect(JSONFoldingUnit.makeFoldModel(text: Self.t1).blocks
                == [JSONBlock(open: 0, close: 45, depth: 0), JSONBlock(open: 9, close: 26, depth: 1)])
        #expect(JSONFoldingUnit.makeFoldModel(text: "{\"s\": \"{\\n[\",\n \"t\": \"a\\\"]\"\n}").blocks
                == [JSONBlock(open: 0, close: 27, depth: 0)])
        #expect(JSONFoldingUnit.makeFoldModel(text: "{\n]\n}").blocks == [JSONBlock(open: 0, close: 2, depth: 0)])
        #expect(JSONFoldingUnit.makeFoldModel(text: "}\n{\n").blocks.isEmpty)
    }

    @Test func markers() {
        let model = JSONFoldingUnit.makeFoldModel(text: "[{\n\"a\": 1\n}]")
        #expect(model.markers(in: NSRange(location: 0, length: 12)).map(\.block.open) == [0])
    }

    @Test func foldingAndSelection() {
        let model = JSONFoldingUnit.makeFoldModel(text: Self.t1)
        let block = model.blocks[1]
        #expect(model.toggle(block, selection: NSRange(location: 15, length: 0)) == NSRange(location: 27, length: 0))
        #expect(model.isHidden(11) && !model.isHidden(10) && !model.isHidden(26) && !model.isHidden(9))
        #expect(model.fold(atEllipsis: 10) == JSONFold(open: 9, close: 26))
        #expect(model.toggle(block, selection: NSRange(location: 9, length: 0)) == NSRange(location: 9, length: 0))
        #expect(model.folds.isEmpty)
        _ = model.foldAll(selection: NSRange(location: 0, length: 0))
        #expect(model.folds == [JSONFold(open: 9, close: 26)])
        #expect(model.reveal(NSRange(location: 15, length: 1)))
        #expect(model.folds.isEmpty)
    }

    @Test func editing() {
        func folded(_ edit: NSRange, _ length: Int) -> [JSONFold] {
            let model = JSONFoldingUnit.makeFoldModel(text: Self.t1)
            _ = model.toggle(model.blocks[1], selection: NSRange(location: 0, length: 0))
            model.textWillChange(in: edit, replacementLength: length)
            return model.folds
        }
        #expect(folded(NSRange(location: 0, length: 0), 1) == [JSONFold(open: 10, close: 27)])
        #expect(folded(NSRange(location: 9, length: 0), 1) == [JSONFold(open: 10, close: 27)])
        #expect(folded(NSRange(location: 27, length: 0), 1) == [JSONFold(open: 9, close: 26)])
        #expect(folded(NSRange(location: 26, length: 0), 1).isEmpty)
        #expect(folded(NSRange(location: 5, length: 1), 0) == [JSONFold(open: 8, close: 25)])

        let model = JSONFoldingUnit.makeFoldModel(text: "{\n\"a\": [\n1\n]\n}")
        _ = model.toggle(JSONBlock(open: 7, close: 11, depth: 1), selection: NSRange(location: 0, length: 0))
        model.textWillChange(in: NSRange(location: 1, length: 0), replacementLength: 1)
        #expect(model.folds == [JSONFold(open: 8, close: 12)])
        model.textDidChange(to: "{\"\n\"a\": [\n1\n]\n}")
        #expect(model.folds.isEmpty)
    }
}

@MainActor
struct FoldingControllerTests {
    @Test func foldAllHidesGlyphsAndKeepsText() {
        let scrollView = NSTextView.scrollableTextView()
        let textView = scrollView.documentView as! NSTextView
        _ = textView.layoutManager
        textView.string = FoldModelTests.t1
        textView.setSelectedRange(NSRange(location: 15, length: 0))
        let model = JSONFoldingUnit.makeFoldModel(text: "")
        let folding = JSONFoldingUnit.makeFolding(model: model)
        folding.attach(to: textView, in: scrollView)
        #expect(scrollView.rulersVisible)
        folding.foldAll()
        #expect(model.folds == [JSONFold(open: 9, close: 26)])
        #expect(textView.selectedRange() == NSRange(location: 27, length: 0))
        let layoutManager = textView.layoutManager!
        #expect(layoutManager.propertyForGlyph(at: layoutManager.glyphIndexForCharacter(at: 12)) == .null)
        #expect(textView.string == FoldModelTests.t1)
        #expect(folding.handleClick(atCharacter: 10))
        #expect(model.folds.isEmpty)
        folding.detach()
        #expect(!scrollView.rulersVisible && !folding.isAttached)
    }
}
