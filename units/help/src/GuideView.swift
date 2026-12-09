// clear-implements: help#2.1
// clear-implements: help#2.2
// clear-implements: help#2.3
// clear-implements: help#2.4
// clear-implements: help#3.1
// clear-implements: help#3.2
// clear-implements: help#3.3
import HelpContract
import Observation
import SwiftUI

@Observable
final class GuideNavigation: GuideNavigating {
    var selection: GuideSection.ID? = GuideContent.welcomeID
}

/// The in-app user guide, opened from the Help menu.
struct GuideView: View {
    let navigation: any GuideNavigating
    /// Shows Markdown read-only at the app's zoom (the rendered pane's read-only view, wired by the app).
    let render: (String) -> AnyView
    @State private var searchText = ""

    var body: some View {
        NavigationSplitView {
            List(selection: selection) {
                ForEach(GuideContent.filtered(GuideContent.chapters, query: searchText)) { chapter in
                    Section(chapter.title) {
                        ForEach(chapter.sections) { section in
                            Label(section.title, systemImage: section.symbol)
                        }
                    }
                }
            }
            .searchable(text: $searchText, placement: .sidebar, prompt: HelpWindows.searchPrompt)
            .navigationSplitViewColumnWidth(min: 200, ideal: 240)
        } detail: {
            let section = GuideContent.displayed(for: navigation.selection)
            render(section.markdown)
                .navigationTitle(section.title)
        }
    }

    private var selection: Binding<GuideSection.ID?> {
        Binding(get: { navigation.selection }, set: { navigation.selection = $0 })
    }
}

extension GuideContent {
    /// The section shown for `selection`, or the first section when there's none.
    static func displayed(for selection: GuideSection.ID?) -> GuideSection {
        section(id: selection) ?? chapters[0].sections[0]
    }

    /// The tab and the Unicode space separators (Zs, all at or below U+3000). Foundation's `.whitespaces` also
    /// holds U+200B (zero width space), which isn't one (help#3.2).
    private static let queryEdgeSpace: CharacterSet = {
        var set = CharacterSet(charactersIn: "\t")
        for scalar in (0...0x3000).lazy.compactMap(Unicode.Scalar.init) where scalar.properties.generalCategory == .spaceSeparator {
            set.insert(scalar)
        }
        return set
    }()

    /// The sidebar's search: chapters keep only the sections whose title or text contains `query`.
    static func filtered(_ chapters: [GuideChapter], query rawQuery: String) -> [GuideChapter] {
        // The tab and every Unicode space separator (Zs) only; white space inside the query is kept.
        let query = rawQuery.trimmingCharacters(in: queryEdgeSpace)
        guard !query.isEmpty else { return chapters }
        return chapters.compactMap { chapter in
            let sections = chapter.sections.filter {
                $0.title.localizedCaseInsensitiveContains(query) || $0.markdown.localizedCaseInsensitiveContains(query)
            }
            return sections.isEmpty ? nil : GuideChapter(id: chapter.id, title: chapter.title, sections: sections)
        }
    }
}
