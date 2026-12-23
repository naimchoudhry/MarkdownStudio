import Testing
import Foundation
import UniformTypeIdentifiers
import DocumentFilesContract
import DocumentFiles

private let specReadable = [
    "net.daringfireball.markdown", "public.plain-text", "public.text", "public.source-code", "public.script",
    "public.shell-script", "public.json", "public.xml", "public.yaml", "com.apple.property-list", "public.data",
]

// MARK: - 3.1 Files the app opens

// clear-clause: document-files#3.1
@Test("document-files#3.1: readableContentTypes are the stated types in the stated order")
func readableTypesList() {
    let actual = Unit.readableContentTypes.map(\.identifier)
    #expect(actual == specReadable, "clause 3.1: expected \(specReadable), got \(actual)")
    #expect(DocumentContentTypes.readableIdentifiers == specReadable, "clause 3.1: contract list expected \(specReadable), got \(DocumentContentTypes.readableIdentifiers)")
    let documentTypes = Unit.Document.readableContentTypes.map(\.identifier)
    #expect(documentTypes == specReadable, "clause 3.1: the document's readableContentTypes expected \(specReadable), got \(documentTypes)")
}

// clear-clause: document-files#3.1
@Test("document-files#3.1: ~/.zshrc, with no recognised type, can be chosen (public.data) and opens as a shell script")
func zshrcOpens() throws {
    let directory = try makeTemporaryDirectory()
    defer { try? FileManager.default.removeItem(at: directory) }
    let url = directory.appendingPathComponent(".zshrc")
    try Data(utf8Bytes("export PATH=$PATH:/x\n")).write(to: url)
    let type = try #require(try url.resourceValues(forKeys: [.contentTypeKey]).contentType, "clause 3.1: the file should have some content type")
    let acceptable = Unit.readableContentTypes.contains { type.conforms(to: $0) }
    #expect(acceptable, "clause 3.1: the file's type \(type.identifier) must conform to one of the readable types")
    let decoded = decode(try Data(contentsOf: url))
    #expect(decoded == .text(scalarValues("export PATH=$PATH:/x\n")), "clause 3.1: expected the file to open, got \(decoded)")
    let format = Unit.format(for: url, text: "export PATH=$PATH:/x\n")
    #expect(format.name == "Shell Script" && format.syntaxLanguage == "shell", "clause 3.1: expected Shell Script/shell, got \(format)")
}

// clear-clause: document-files#3.1
@Test("document-files#3.1: an unrecognised type does not stop a text file opening (requirement 1 decides)")
func unknownTypeStillOpens() {
    #expect(DocumentContentTypes.readableIdentifiers.last == "public.data", "clause 3.1: public.data must be the catch-all, got \(String(describing: DocumentContentTypes.readableIdentifiers.last))")
    #expect(decode(utf8Bytes("just text")) == .text(scalarValues("just text")), "clause 3.1: text opens whatever its type")
    #expect(decode([0x00, 0x01, 0x02]) == .failure(.binary), "clause 3.1: binary is still refused by requirement 1")
}

// MARK: - 3.2 Info.plist document types

// clear-clause: document-files#3.2
@Test("document-files#3.2: the declared document types are the four stated, in order, all Editor")
func infoPlistDeclarations() {
    let declarations = DocumentTypeDeclaration.infoPlist
    #expect(declarations.map(\.name) == ["Markdown Document", "Plain Text Document", "Source Code and Text File", "Other File"], "clause 3.2: names, got \(declarations.map(\.name))")
    #expect(declarations.map(\.role) == ["Editor", "Editor", "Editor", "Editor"], "clause 3.2: roles, got \(declarations.map(\.role))")
    #expect(declarations.map(\.rank) == [.default, .alternate, .alternate, .alternate], "clause 3.2: ranks, got \(declarations.map(\.rank))")
    #expect(declarations[0].contentTypes == ["net.daringfireball.markdown"], "clause 3.2: Markdown types, got \(declarations[0].contentTypes)")
    #expect(declarations[1].contentTypes == ["public.plain-text"], "clause 3.2: Plain Text types, got \(declarations[1].contentTypes)")
    #expect(declarations[2].contentTypes == ["public.text", "public.source-code", "public.script", "public.shell-script", "public.json", "public.xml", "public.yaml", "com.apple.property-list"], "clause 3.2: Source Code types, got \(declarations[2].contentTypes)")
    #expect(declarations[3].contentTypes == ["public.data", "public.unix-executable"], "clause 3.2: Other File types, got \(declarations[3].contentTypes)")
}

// clear-clause: document-files#3.2
@Test("document-files#3.2: only Markdown is the default app's type")
func onlyMarkdownIsDefaultRank() {
    let defaults = DocumentTypeDeclaration.infoPlist.filter { $0.rank == .default }
    #expect(defaults.count == 1 && defaults.first?.contentTypes == ["net.daringfireball.markdown"], "clause 3.2: expected only Markdown at rank Default, got \(defaults)")
}

// clear-clause: document-files#3.2, document-files#3.1
@Test("document-files#3.2: every readable type is declared, plus public.unix-executable, so Finder offers the app for them")
func declarationsCoverReadableTypes() {
    let declared = DocumentTypeDeclaration.infoPlist.flatMap(\.contentTypes)
    for identifier in DocumentContentTypes.readableIdentifiers {
        #expect(declared.contains(identifier), "clause 3.2: \(identifier) is readable (3.1) but not declared")
    }
    #expect(declared.contains("public.unix-executable"), "clause 3.2: public.unix-executable must be declared for executable scripts")
    #expect(Set(declared).count == declared.count, "clause 3.2: a type is declared twice: \(declared)")
}

// clear-clause: document-files#3.2
@Test("document-files#3.2: Finder's Open With lists the app for README or an executable script; .md opens it by default", .disabled("BACKLOG: needs a UI scenario test"))
func finderOpenWith() {
    // The shipped Info.plist isn't reachable from the unit (contract gap: only `DocumentTypeDeclaration.infoPlist`
    // is exposed, not the plist the app is built with). Scenario: in Finder, Open With for README and for an
    // executable script lists Markdown Studio; double-clicking a .md file opens it when no other app is chosen.
}

// MARK: - 3.3 Imported Markdown type

// clear-clause: document-files#3.3
@Test("document-files#3.3: the Markdown type's identifier, extensions and MIME type")
func markdownTypeConstants() {
    #expect(DocumentContentTypes.markdownIdentifier == "net.daringfireball.markdown", "clause 3.3: identifier, got \(DocumentContentTypes.markdownIdentifier)")
    #expect(DocumentContentTypes.markdownExtensions == ["md", "markdown", "mdown", "mkd"], "clause 3.3: extensions, got \(DocumentContentTypes.markdownExtensions)")
    #expect(DocumentContentTypes.markdownMIMEType == "text/markdown", "clause 3.3: MIME type, got \(DocumentContentTypes.markdownMIMEType)")
}

// clear-clause: document-files#3.3
@Test("document-files#3.3: notes.mkd is a Markdown document")
func mkdIsMarkdown() {
    let actual = Unit.format(for: fileURL("/tmp/notes.mkd"), text: "")
    #expect(actual == .markdown, "clause 3.3: expected Markdown, got \(actual)")
}

// clear-clause: document-files#3.3
@Test("document-files#3.3: the app imports the Markdown type (description, conformance, not owned)", .disabled("BACKLOG: needs a UI scenario test"))
func markdownTypeIsImported() {
    // Contract gap: the contract carries the identifier, extensions and MIME type, but not whether the app
    // declares the type as imported or exported, its description "Markdown Document" or that it conforms to
    // public.plain-text. Those live in the app's Info.plist (UTImportedTypeDeclarations), which a unit test
    // can't read through the contract.
}
