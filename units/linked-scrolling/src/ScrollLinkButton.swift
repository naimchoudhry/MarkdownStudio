// clear-implements: linked-scrolling#1.1
// clear-implements: linked-scrolling#1.2
// clear-implements: linked-scrolling#1.3
// clear-implements: linked-scrolling#3.3
import SwiftUI
import LinkedScrollingContract

/// Toggles linked scrolling, plus a menu choosing which pane the other aligns to when linking is turned on.
struct ScrollLinkButton<Controller: LinkedScrollingControlling>: View {
    @Bindable var scrollSync: Controller
    /// "Markdown" or "HTML", naming the source pane.
    let sourceName: String

    private func title(_ pane: ScrollPane) -> String { pane == .source ? sourceName : "Rendered" }

    private var isLinked: Binding<Bool> {
        Binding(get: { scrollSync.isLinked }, set: { scrollSync.setLinked($0) })
    }

    var body: some View {
        ControlGroup {
            Toggle(isOn: isLinked) {
                Label("Link Scrolling", systemImage: "arrow.up.and.down.text.horizontal")
            }
            .toggleStyle(.button)
            .help(scrollSync.isLinked
                  ? "Scrolling is linked (⌥⌘L). Click to scroll the panes independently."
                  : "Scrolling is independent (⌥⌘L). Click to link and align to the \(title(scrollSync.anchor)) pane.")

            Menu {
                Picker("When Linking, Align To", selection: $scrollSync.anchor) {
                    ForEach(ScrollPane.allCases) { pane in
                        Text("\(title(pane)) Pane").tag(pane)
                    }
                }
                .pickerStyle(.inline)
                Divider()
                Button("Align Rendered to \(sourceName) Now") { scrollSync.align(to: .source) }
                Button("Align \(sourceName) to Rendered Now") { scrollSync.align(to: .rendered) }
            } label: {
                Label("Scrolling Options", systemImage: "chevron.down")
            }
            .menuIndicator(.hidden)
            .help("Choose which pane to align to")
        } label: {
            Label("Link Scrolling", systemImage: "arrow.up.and.down.text.horizontal")
        }
    }
}
