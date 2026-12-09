// clear-implements: html-pages#3.1
// clear-implements: html-pages#3.2
// clear-implements: html-pages#5.1
// clear-implements: outline-folding#2.1
// clear-implements: outline-folding#2.6
// clear-implements: rendered-editing#3.2
// clear-implements: rendered-editing#3.3
// clear-implements: rendered-editing#3.4
// clear-implements: rendered-editing#3.5
// clear-implements: rendered-editing#3.6
// clear-implements: rendered-editing#3.7
// clear-implements: rendered-editing#10.3
import SwiftUI
import RenderedPaneContract

/// Formatting controls shown above the rendered view.
struct FormattingToolbar: View {
    let controller: any EditorControlling
    /// Shown first, followed by a separator: the Show Source Pane button while the source pane is hidden.
    let leadingAccessory: AnyView?
    /// HTML pages get the formatting that maps onto plain HTML tags, and a switch to run the page's scripts.
    var isHTML = false
    @State private var linkURL = ""

    private var state: FormattingState { controller.formattingState }

    private var isEditingLink: Binding<Bool> {
        Binding(get: { controller.isEditingLink }, set: { controller.isEditingLink = $0 })
    }

    private var runsScripts: Binding<Bool> {
        Binding(get: { controller.runsScripts }, set: { controller.runsScripts = $0 })
    }

    var body: some View {
        HStack(spacing: 0) {
            ScrollView(.horizontal, showsIndicators: false) {
                editingControls
                    .padding(.leading, 10)
            }

            // View controls, kept at the right edge.
            HStack(spacing: 4) {
                separator
                if isHTML {
                    scriptsToggle
                } else {
                    outlineMenu
                }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .padding(.trailing, 10)
        }
        .frame(height: 36)
        .background(.bar)
    }

    private var editingControls: some View {
        HStack(spacing: 4) {
            if let leadingAccessory {
                leadingAccessory
                separator
            }

            formattingControls
                .disabled(isHTML && controller.runsScripts)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }

    private var formattingControls: some View {
        HStack(spacing: 4) {
            Picker("Text Style", selection: textStyle) {
                ForEach(TextStyle.allCases) { style in
                    Text(style.title).tag(style)
                }
            }
            .labelsHidden()
            .fixedSize()
            .help("Text style")

            separator

            toggle("Bold", systemImage: "bold", shortcut: "⌘B", isOn: state.bold) { controller.perform(.bold) }
            toggle("Italic", systemImage: "italic", shortcut: "⌘I", isOn: state.italic) { controller.perform(.italic) }
            toggle("Strikethrough", systemImage: "strikethrough", shortcut: "⇧⌘X", isOn: state.strikethrough) {
                controller.perform(.strikethrough)
            }
            toggle("Inline Code", systemImage: "chevron.left.forwardslash.chevron.right", shortcut: "⌥⌘C", isOn: state.inlineCode) {
                controller.perform(.inlineCode)
            }
            Button("Clear Formatting", systemImage: "eraser") { controller.perform(.clearFormatting) }
                .help("Clear Formatting")

            separator

            if isHTML {
                // HTML lists have no bullet characters to choose between, and no checklists.
                toggle("Bulleted List", systemImage: "list.bullet", shortcut: "⇧⌘7", isOn: state.list == .bullet) {
                    controller.toggleBulletList()
                }
            } else {
                bulletMenu
            }
            toggle("Numbered List", systemImage: "list.number", shortcut: "⇧⌘9", isOn: state.list == .ordered) {
                controller.toggleNumberedList()
            }
            if !isHTML {
                toggle("Checklist", systemImage: "checklist", shortcut: "⇧⌘L", isOn: state.task) {
                    controller.perform(.checklist)
                }
            }

            separator

            toggle("Block Quote", systemImage: "text.quote", shortcut: "⌘'", isOn: state.quote) { controller.perform(.quote) }
            toggle("Code Block", systemImage: "curlybraces.square", shortcut: nil, isOn: state.textStyle == .codeBlock) {
                controller.perform(.textStyle(.codeBlock))
            }
            toggle("Link", systemImage: "link", shortcut: "⌘K", isOn: state.link != nil) {
                controller.isEditingLink = true
            }
            .popover(isPresented: isEditingLink, arrowEdge: .bottom) { linkEditor }
            Button("Horizontal Rule", systemImage: "minus") { controller.perform(.horizontalRule) }
                .help("Horizontal Rule")
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }

    /// Runs the page's own scripts. Editing in this pane is paused meanwhile, since scripts may change the page.
    private var scriptsToggle: some View {
        Toggle(isOn: runsScripts) {
            Label("Run Scripts", systemImage: "play.rectangle")
        }
        .toggleStyle(.button)
        .help(controller.runsScripts
              ? "The page's scripts are running, and it can't be edited here. Click to stop them and edit the page."
              : "Run the page's scripts, as a browser would. Editing here is paused while they run.")
    }

    private var textStyle: Binding<TextStyle> {
        Binding(get: { state.textStyle }, set: { controller.perform(.textStyle($0)) })
    }

    private var separator: some View {
        Divider().frame(height: 18).padding(.horizontal, 4)
    }

    private func toggle(
        _ title: String,
        systemImage: String,
        shortcut: String?,
        isOn: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Toggle(isOn: Binding(get: { isOn }, set: { _ in action() })) {
            Label(title, systemImage: systemImage)
        }
        .toggleStyle(.button)
        .help(shortcut.map { "\(title) (\($0))" } ?? title)
    }

    private var bulletMenu: some View {
        Menu {
            Picker("Bullet Style", selection: bulletStyle) {
                ForEach(BulletStyle.allCases) { style in
                    Text(style.title).tag(Optional(style))
                }
            }
            .pickerStyle(.inline)
            Divider()
            Button("Remove List") { controller.perform(.removeList) }
                .disabled(state.list == .none)
        } label: {
            Label("Bulleted List", systemImage: "list.bullet")
        } primaryAction: {
            controller.toggleBulletList()
        }
        .menuStyle(.button)
        .fixedSize()
        .tint(state.list == .bullet ? .accentColor : nil)
        .help("Bulleted List (⇧⌘7) — click the arrow for bullet styles")
    }

    /// Chooses which title levels the rendered view shows; sections can also be folded by hand.
    private var outlineMenu: some View {
        Menu {
            outlineToggle("Show Everything", choice: .showEverything)
            Divider()
            outlineToggle("Title 1 Only", choice: .titles1)
            ForEach(OutlineChoice.allCases.filter { $0.rawValue >= 2 }, id: \.self) { choice in
                outlineToggle("Titles 1–\(choice.rawValue)", choice: choice)
            }
            Divider()
            Button("Collapse All Sections") { controller.perform(.collapseAllSections) }
            Button("Expand All Sections") { controller.perform(.outline(.showEverything)) }
        } label: {
            Label("Outline", systemImage: "list.bullet.indent")
        }
        .menuIndicator(.visible)
        .fixedSize()
        .tint(state.outline != .everything ? .accentColor : nil)
        .help("Show only titles up to a chosen level, or collapse and expand all sections")
    }

    private func outlineToggle(_ title: String, choice: OutlineChoice) -> some View {
        Toggle(title, isOn: Binding(get: { state.outline.rawValue == choice.rawValue },
                                    set: { _ in controller.perform(.outline(choice)) }))
    }

    private var bulletStyle: Binding<BulletStyle?> {
        Binding(get: { state.bulletStyle }, set: { style in
            if let style { controller.perform(.bullets(style)) }
        })
    }

    private var linkEditor: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(state.link == nil ? "Add Link" : "Edit Link").font(.headline)
            TextField("https://example.com", text: $linkURL)
                .textFieldStyle(.roundedBorder)
                .frame(width: 280)
                .onSubmit(applyLink)
            HStack {
                if state.link != nil {
                    Button("Remove Link") {
                        controller.isEditingLink = false
                        controller.perform(.link(""))
                    }
                }
                Spacer()
                Button("Cancel", role: .cancel) { controller.isEditingLink = false }
                    .keyboardShortcut(.cancelAction)
                Button("Apply", action: applyLink)
                    .keyboardShortcut(.defaultAction)
                    .disabled(linkURL.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding()
        .onAppear { linkURL = state.link ?? "" }
    }

    private func applyLink() {
        let url = linkURL.trimmingCharacters(in: .whitespaces)
        guard !url.isEmpty else { return }
        controller.isEditingLink = false
        controller.perform(.link(url))
    }
}
